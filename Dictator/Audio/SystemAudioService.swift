import AVFoundation
import CoreAudio
import Observation

/// Captures app output through a private Core Audio tap. The source audio is streamed only
/// into the local speech recognizer and is never written to disk.
@MainActor @Observable
final class SystemAudioService {
    private(set) var isRunning = false
    private(set) var level: Float = 0
    private(set) var error: String?

    @ObservationIgnored let sink = AudioSink()
    @ObservationIgnored private var tapID: AudioObjectID?
    @ObservationIgnored private var aggregateID: AudioObjectID?
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var startGeneration = 0
    @ObservationIgnored private let levelMailbox = AudioLevelMailbox()
    @ObservationIgnored private let systemAudioQueue = DispatchQueue(label: "com.ruddvz.dictator.system-audio", qos: .userInitiated)
    @ObservationIgnored private let requestMicrophoneAccess: () async -> Bool

    init(requestMicrophoneAccess: @escaping () async -> Bool = {
        await AVCaptureDevice.requestAccess(for: .audio)
    }) {
        self.requestMicrophoneAccess = requestMicrophoneAccess
    }

    func start(includeMicrophone: Bool = false, microphoneDeviceID: AudioDeviceID? = nil) async {
        guard !isRunning else { return }
        startGeneration += 1
        let generation = startGeneration
        error = nil

        guard #available(macOS 14.2, *) else {
            error = "System audio capture requires macOS 14.2 or later. Choose Microphone instead."
            return
        }

        var microphoneUID: String?
        if includeMicrophone {
            let microphoneAuthorized = await requestMicrophoneAccess()
            guard generation == startGeneration else { return }
            guard microphoneAuthorized else {
                error = "Microphone access denied. Enable it in System Settings › Privacy & Security, or choose System audio only."
                return
            }
            guard let microphoneID = microphoneDeviceID ?? AudioDevices.defaultInputID(),
                  let uid = AudioDevices.uid(of: microphoneID) else {
                error = "The selected microphone is no longer available. Choose another microphone or use System audio only."
                return
            }
            microphoneUID = uid
        }

        let sink = self.sink
        let mailbox = self.levelMailbox
        mailbox.reset()
        sink.setLevelHandler { [weak self] level in
            guard mailbox.offer(level) else { return }
            Task { @MainActor [weak self] in
                guard let self, self.isRunning else {
                    _ = mailbox.take()
                    return
                }
                self.level = mailbox.take().level
            }
        }

        enum SetupOutcome: @unchecked Sendable {
            case started(tapID: AudioObjectID, aggregateID: AudioObjectID, engine: AVAudioEngine)
            case failed(String)
        }

        let outcome: SetupOutcome = await withCheckedContinuation { continuation in
            systemAudioQueue.async {
                let description = CATapDescription(monoGlobalTapButExcludeProcesses: [])
                description.name = "Dictator Meeting Audio"
                description.isPrivate = true
                description.muteBehavior = .unmuted

                var createdTap = AudioObjectID(kAudioObjectUnknown)
                let tapStatus = AudioHardwareCreateProcessTap(description, &createdTap)
                guard tapStatus == noErr else {
                    continuation.resume(returning: .failed(Self.statusMessage("create the system audio tap", status: tapStatus)))
                    return
                }

                guard let tapUID = Self.uid(for: createdTap) else {
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed("macOS created an audio tap but did not return its identifier."))
                    return
                }

                let aggregateDescription = Self.aggregateDescription(tapUID: tapUID, microphoneUID: microphoneUID)
                var createdAggregate = AudioObjectID(kAudioObjectUnknown)
                let aggregateStatus = AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary,
                                                                          &createdAggregate)
                guard aggregateStatus == noErr else {
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed(Self.statusMessage("prepare a private audio input", status: aggregateStatus)))
                    return
                }

                let engine = AVAudioEngine()
                let input = engine.inputNode
                guard let audioUnit = input.audioUnit else {
                    _ = AudioHardwareDestroyAggregateDevice(createdAggregate)
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed("macOS did not provide an audio input for the system audio tap."))
                    return
                }
                var deviceID = createdAggregate
                let deviceStatus = AudioUnitSetProperty(
                    audioUnit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                    &deviceID, UInt32(MemoryLayout<AudioDeviceID>.size))
                guard deviceStatus == noErr else {
                    _ = AudioHardwareDestroyAggregateDevice(createdAggregate)
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed(Self.statusMessage("connect the private audio input", status: deviceStatus)))
                    return
                }

                let format = input.outputFormat(forBus: 0)
                guard format.sampleRate > 0, format.channelCount > 0 else {
                    _ = AudioHardwareDestroyAggregateDevice(createdAggregate)
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed("The system audio source has no usable audio format."))
                    return
                }
                guard format.commonFormat == .pcmFormatFloat32, !format.isInterleaved else {
                    _ = AudioHardwareDestroyAggregateDevice(createdAggregate)
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed("This Mac’s meeting audio format cannot be mixed safely. Choose Microphone or System audio only."))
                    return
                }

                input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(for: sink))
                do {
                    engine.prepare()
                    try engine.start()
                    continuation.resume(returning: .started(tapID: createdTap, aggregateID: createdAggregate, engine: engine))
                } catch {
                    input.removeTap(onBus: 0)
                    engine.stop()
                    _ = AudioHardwareDestroyAggregateDevice(createdAggregate)
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                    continuation.resume(returning: .failed("Meeting audio capture could not start. Check System Settings › Privacy & Security for microphone and System Audio Recording access. \(error.localizedDescription)"))
                }
            }
        }

        switch outcome {
        case .failed(let message):
            sink.setLevelHandler(nil)
            levelMailbox.reset()
            if generation == startGeneration {
                error = message
            }
        case .started(let createdTap, let createdAggregate, let createdEngine):
            guard generation == startGeneration else {
                sink.setLevelHandler(nil)
                levelMailbox.reset()
                systemAudioQueue.async {
                    createdEngine.inputNode.removeTap(onBus: 0)
                    createdEngine.stop()
                    _ = AudioHardwareDestroyAggregateDevice(createdAggregate)
                    _ = AudioHardwareDestroyProcessTap(createdTap)
                }
                return
            }
            self.tapID = createdTap
            self.aggregateID = createdAggregate
            self.engine = createdEngine
            isRunning = true
        }
    }

    nonisolated static func aggregateDescription(tapUID: String, microphoneUID: String?) -> [String: Any] {
        var description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Dictator Meeting Audio",
            kAudioAggregateDeviceUIDKey: "com.ruddvz.dictator.meeting.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: 1,
            kAudioAggregateDeviceIsStackedKey: 0,
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: tapUID,
                kAudioSubTapDriftCompensationKey: 1
            ]],
            kAudioAggregateDeviceTapAutoStartKey: 1
        ]

        if let microphoneUID {
            description[kAudioAggregateDeviceSubDeviceListKey] = [[
                kAudioSubDeviceUIDKey: microphoneUID,
                kAudioSubDeviceDriftCompensationKey: 1
            ]]
            description[kAudioAggregateDeviceMainSubDeviceKey] = microphoneUID
        }
        return description
    }

    func stop() {
        startGeneration += 1
        guard isRunning || tapID != nil || aggregateID != nil else { return }
        tearDown()
        isRunning = false
        level = 0
    }

    private func tearDown() {
        let engineToStop = engine
        let aggregateToDestroy = aggregateID
        let tapToDestroy = tapID
        engine = nil
        aggregateID = nil
        tapID = nil
        sink.setLevelHandler(nil)
        levelMailbox.reset()

        guard engineToStop != nil || aggregateToDestroy != nil || tapToDestroy != nil else { return }
        systemAudioQueue.async {
            if let engineToStop {
                engineToStop.inputNode.removeTap(onBus: 0)
                engineToStop.stop()
            }
            if let aggregateToDestroy {
                _ = AudioHardwareDestroyAggregateDevice(aggregateToDestroy)
            }
            if #available(macOS 14.2, *), let tapToDestroy {
                _ = AudioHardwareDestroyProcessTap(tapToDestroy)
            }
        }
    }

    nonisolated private static func uid(for tapID: AudioObjectID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var uid: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &uid) {
            AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, $0)
        }
        guard status == noErr, let uid else { return nil }
        return uid.takeRetainedValue() as String
    }

    nonisolated private static func statusMessage(_ operation: String, status: OSStatus) -> String {
        "Could not \(operation) (Core Audio error \(status)). Check System Settings › Privacy & Security › System Audio Recording."
    }

    nonisolated private static func tapBlock(for sink: AudioSink) -> AVAudioNodeTapBlock {
        { buffer, time in
            guard let speechBuffer = monoBuffer(from: buffer) else { return }
            sink.dispatch(speechBuffer, time)
        }
    }

    nonisolated static func monoBuffer(from buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard buffer.format.commonFormat == .pcmFormatFloat32,
              !buffer.format.isInterleaved,
              let inputChannels = buffer.floatChannelData else { return nil }
        let channelCount = Int(buffer.format.channelCount)
        guard channelCount > 0 else { return nil }
        guard channelCount > 1 else { return buffer }

        guard let monoFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                              sampleRate: buffer.format.sampleRate,
                                              channels: 1,
                                              interleaved: false),
              let mono = AVAudioPCMBuffer(pcmFormat: monoFormat, frameCapacity: buffer.frameLength),
              let output = mono.floatChannelData?[0] else { return nil }
        mono.frameLength = buffer.frameLength
        let frames = Int(buffer.frameLength)
        let scale = 1 / Float(channelCount)
        for frame in 0..<frames {
            var sample: Float = 0
            for channel in 0..<channelCount {
                sample += inputChannels[channel][frame]
            }
            output[frame] = sample * scale
        }
        return mono
    }
}
