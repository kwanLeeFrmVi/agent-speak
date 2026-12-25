// Renders text with a Siri voice: swift agent-speak-voice.swift <voice id> <output file>, text on stdin.
// Must run interpreted: macOS shows Siri voices to Apple's swift runner, not to compiled programs.
import AVFoundation

let args = CommandLine.arguments
let text = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
guard args.count == 3, let voice = AVSpeechSynthesisVoice(identifier: args[1]) else { exit(1) }

let utterance = AVSpeechUtterance(string: text)
utterance.voice = voice
let synthesizer = AVSpeechSynthesizer()
var file: AVAudioFile?
var done = false
synthesizer.write(utterance) { buffer in
    guard let pcm = buffer as? AVAudioPCMBuffer, pcm.frameLength > 0 else { done = true; return }
    do {
        if file == nil {
            file = try AVAudioFile(forWriting: URL(fileURLWithPath: args[2]), settings: pcm.format.settings,
                                   commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
        }
        try file?.write(from: pcm)
    } catch { exit(1) }
}
while !done { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
let wrote = file != nil
file = nil  // closes the file
exit(wrote ? 0 : 1)
