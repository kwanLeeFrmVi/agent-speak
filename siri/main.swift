// Renders text from stdin with the voice chosen in System Settings > Siri > Voice.
// Usage: agent-speak-siri <output.caf>
import AudioToolbox
import Foundation
import SiriTTSService

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("agent-speak-siri: \(message)\n".utf8))
    exit(1)
}

/// Writes the audio as macOS delivers it (PCM or Opus) to a CAF file.
final class Writer: @unchecked Sendable {
    private let url: URL
    private var file: AudioFileID?
    private var format = AudioStreamBasicDescription()
    private var packets: Int64 = 0

    init(_ url: URL) { self.url = url }

    func append(_ chunk: AudioData) {
        guard chunk.packetCount > 0, !chunk.audioData.isEmpty else { return }
        var asbd = chunk.asbd
        if file == nil {
            format = asbd
            guard AudioFileCreateWithURL(url as CFURL, kAudioFileCAFType, &asbd, .eraseFile, &file) == noErr else { fail("cannot create file") }
        }
        guard let file, asbd.mFormatID == format.mFormatID, asbd.mSampleRate == format.mSampleRate else { fail("audio format changed") }
        var count = UInt32(chunk.packetCount)
        let status = chunk.audioData.withUnsafeBytes { audio in
            chunk.packetDescriptions.withUnsafeBytes { descriptions in
                AudioFileWritePackets(file, false, UInt32(audio.count),
                                      descriptions.bindMemory(to: AudioStreamPacketDescription.self).baseAddress,
                                      packets, &count, audio.baseAddress!)
            }
        }
        guard status == noErr else { fail("cannot write audio (\(status))") }
        packets += Int64(count)
    }

    func close() -> Bool {
        if let file { AudioFileClose(file) }
        return packets > 0
    }
}

func set(_ value: Any, _ key: String, on object: NSObject) {
    let setter = NSSelectorFromString("set" + key.prefix(1).uppercased() + key.dropFirst() + ":")
    if object.responds(to: setter) { object.setValue(value, forKey: key) }
}

guard CommandLine.arguments.count == 2 else { fail("usage: agent-speak-siri <output.caf>") }
let text = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
guard let choice = UserDefaults(suiteName: "com.apple.assistant.backedup")?.dictionary(forKey: "Output Voice"),
      let name = choice["Name"] as? String, let language = choice["Language"] as? String
else { fail("no Siri voice is set") }

let session = DaemonSession()
// macOS gives the expressive voices only to clients it knows, so this uses the id
// of Apple's own tool. With any other id you get the older version of the voice.
session._clientId = "com.apple.siritts-tool"

func matches(_ voice: SynthesisVoice) -> Bool { voice.name == name && voice.language == language }
var voice = try? await session.predefinedVoices().first(where: matches)
if voice == nil {
    voice = await withCheckedContinuation { reply in
        session.downloadedVoices(matching: nil) { reply.resume(returning: $0.first(where: matches)) }
    }
}
guard let voice else { fail("voice \(name) (\(language)) is not available") }

let request = SynthesisRequest(text: text, voice: voice)
set(true, "privacySensitive", on: request.synthesisContext)  // keeps the text out of system logs
if let pace = choice["PacePreset"] as? Int { set(pace, "voicePacePreset", on: request.synthesisContext) }
if let level = choice["ExpressivityPreset"] as? Int { set(level, "voiceExpressivityPreset", on: request.synthesisContext) }
if ProcessInfo.processInfo.environment["AGENT_SPEAK_DEBUG"] != nil {
    // Shows which voice macOS really used; "fmvoice" means expressive.
    let report: @convention(block) (NSObject) -> Void = {
        if $0.responds(to: NSSelectorFromString("voiceAssetKey")) { print("used", $0.value(forKey: "voiceAssetKey") ?? "unknown") }
    }
    set(report, "didReportInstrument", on: request)
}

let writer = Writer(URL(fileURLWithPath: CommandLine.arguments[1]))
let queue = DispatchQueue(label: "writer")
request.synthesisContext.didGenerateAudio = { chunk in queue.sync { writer.append(chunk) } }
let failure: Error? = await withCheckedContinuation { done in
    session.synthesize(request: request) { done.resume(returning: $0) }
}
if let failure { fail(failure.localizedDescription) }
guard queue.sync(execute: { writer.close() }) else { fail("no audio") }
