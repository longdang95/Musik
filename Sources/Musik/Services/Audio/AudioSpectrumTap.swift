import CoreAudio
import Foundation
import os

struct AudioSpectrumState: Equatable, Sendable {
    var levels: AudioSpectrumLevels
    var waveform = AudioWaveform()
    var hasObservedAudio = false
    var publishCount: UInt64 = 0
}

protocol AudioSpectrumCapturing: AnyObject {
    var snapshot: AudioSpectrumState { get }
    func start() throws(EqualizerAudioEngine.StartFailure)
    func stop()
}

final class AudioSpectrumTap: AudioSpectrumCapturing {
    private final class Renderer {
        let analyzer: AudioSpectrumAnalyzer
        let state: OSAllocatedUnfairLock<AudioSpectrumState>
        private var observedAudio = false

        init(analyzer: AudioSpectrumAnalyzer) {
            self.analyzer = analyzer
            self.state = OSAllocatedUnfairLock(initialState: AudioSpectrumState(levels: analyzer.levels))
        }

        var snapshot: AudioSpectrumState {
            self.state.withLock { $0 }
        }

        func process(input: UnsafePointer<AudioBufferList>?, frameCount: Int) {
            guard frameCount > 0, let input else { return }
            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
            guard let leftBuffer = buffers.first, let left = Self.samples(leftBuffer, frameCount: frameCount) else { return }
            let right = buffers.count > 1 ? Self.samples(buffers[1], frameCount: frameCount) : nil
            if !self.observedAudio, Self.containsSignal(left: left, right: right, frameCount: frameCount) {
                self.observedAudio = true
            }
            guard self.analyzer.push(left: left, right: right, frameCount: frameCount) else { return }
            let levels = self.analyzer.levels
            let waveform = self.analyzer.waveform
            let observed = self.observedAudio
            self.state.withLockIfAvailable { state in
                state.levels = levels
                state.waveform = waveform
                state.hasObservedAudio = observed
                state.publishCount &+= 1
            }
        }

        private static func samples(_ buffer: AudioBuffer, frameCount: Int) -> UnsafePointer<Float>? {
            guard let data = buffer.mData else { return nil }
            return UnsafePointer(data.bindMemory(to: Float.self, capacity: frameCount))
        }

        private static func containsSignal(left: UnsafePointer<Float>, right: UnsafePointer<Float>?, frameCount: Int) -> Bool {
            for frame in 0 ..< frameCount {
                if left[frame] != 0 || (right?[frame] ?? 0) != 0 {
                    return true
                }
            }
            return false
        }
    }

    private struct Running {
        let tap: ProcessTap
        let procID: AudioDeviceIOProcID
        let renderer: Renderer
    }

    private let source: ProcessTap.Source
    private let bandCount: Int
    private var running: Running?

    init(source: ProcessTap.Source, bandCount: Int) {
        self.source = source
        self.bandCount = bandCount
    }

    var snapshot: AudioSpectrumState {
        self.running?.renderer.snapshot ?? AudioSpectrumState(levels: .silent(count: self.bandCount))
    }

    deinit {
        self.stop()
    }

    func start() throws(EqualizerAudioEngine.StartFailure) {
        guard self.running == nil else { return }
        let tap = try ProcessTap.create(purpose: .visualizer, source: self.source)
        do {
            self.running = try self.startIOProc(tap)
        } catch {
            tap.destroy()
            throw error
        }
    }

    func stop() {
        guard let running = self.running else { return }
        self.running = nil
        AudioDeviceStop(running.tap.aggregateID, running.procID)
        AudioDeviceDestroyIOProcID(running.tap.aggregateID, running.procID)
        running.tap.destroy()
    }

    private func startIOProc(_ tap: ProcessTap) throws(EqualizerAudioEngine.StartFailure) -> Running {
        guard let rate = ProcessTap.read(tap.aggregateID, kAudioDevicePropertyNominalSampleRate, Float64(0)), rate > 0 else {
            throw .invalidTapFormat
        }
        let renderer = Renderer(analyzer: AudioSpectrumAnalyzer(sampleRate: Float(rate), bandCount: self.bandCount))
        var procID: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, tap.aggregateID, nil) { _, input, _, output, _ in
            Self.silence(output)
            let bytes = UnsafeMutableAudioBufferListPointer(output).first?.mDataByteSize ?? 0
            renderer.process(input: input, frameCount: Int(bytes) / MemoryLayout<Float>.size)
        }
        guard status == noErr, let procID else { throw .ioProcInstall(status) }
        let startStatus = AudioDeviceStart(tap.aggregateID, procID)
        guard startStatus == noErr else {
            AudioDeviceDestroyIOProcID(tap.aggregateID, procID)
            throw .engineStart(startStatus)
        }
        return Running(tap: tap, procID: procID, renderer: renderer)
    }

    private static func silence(_ output: UnsafeMutablePointer<AudioBufferList>?) {
        guard let output else { return }
        for buffer in UnsafeMutableAudioBufferListPointer(output) {
            guard let data = buffer.mData else { continue }
            memset(data, 0, Int(buffer.mDataByteSize))
        }
    }
}
