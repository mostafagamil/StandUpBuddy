//
//  SoundService.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation
import AVFoundation

/// Protocol defining the sound playback interface.
protocol SoundServiceProtocol {
    /// Get list of all available sounds (bundled + custom)
    func availableSounds() -> [String]

    /// Play a sound alert (for phase transitions)
    func play(soundName: String)

    /// Preview a sound (for sound selection UI)
    func preview(soundName: String)
}

/// Manages audio playback for phase transition alerts.
///
/// ## Features
/// - Bundled sounds: Chime, Soft, Bell, Ding, Swoosh
/// - Custom sound support: User can add .wav/.mp3 files
/// - Preview functionality for sound selection
/// - Respect focus mode setting
///
/// ## Custom Sounds
/// Location: `~/Library/Application Support/com.standupbuddy.StandUpBuddy/Sounds/`
/// Users can add audio files via "Browse..." button in preferences.
///
/// ## Implementation
/// Uses AVAudioPlayer for playback with strong reference retention during play.
class SoundService: SoundServiceProtocol {
    private var audioPlayer: AVAudioPlayer?
    private let customSoundsDirectory: URL

    init() {
        let supportDir = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        let appDir = supportDir.appendingPathComponent("StandUpBuddy", isDirectory: true)
        customSoundsDirectory = appDir.appendingPathComponent("Sounds", isDirectory: true)

        // Create custom sounds directory if it doesn't exist
        try? FileManager.default.createDirectory(
            at: customSoundsDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    func availableSounds() -> [String] {
        var sounds: [String] = []

        // Built-in bundled sounds
        let bundledSounds = ["Chime", "Soft", "Bell", "Ding"]
        sounds.append(contentsOf: bundledSounds)

        // Custom user sounds
        if let customFiles = try? FileManager.default.contentsOfDirectory(
            at: customSoundsDirectory,
            includingPropertiesForKeys: nil
        ) {
            let customSoundNames = customFiles
                .filter { url in
                    let ext = url.pathExtension.lowercased()
                    return ["aiff", "wav", "mp3", "caf"].contains(ext)
                }
                .map { $0.deletingPathExtension().lastPathComponent }

            sounds.append(contentsOf: customSoundNames)
        }

        return sounds.sorted()
    }

    func play(soundName: String) {
        guard let url = findSoundURL(for: soundName) else {
            print("Sound not found: \(soundName)")
            return
        }

        playAudio(from: url)
    }

    func preview(soundName: String) {
        play(soundName: soundName)
    }

    // MARK: - Private Methods

    private func findSoundURL(for soundName: String) -> URL? {
        // Check bundled resources first
        let extensions = ["caf", "aiff", "wav", "mp3"]
        for ext in extensions {
            if let url = Bundle.main.url(forResource: soundName, withExtension: ext) {
                return url
            }
        }

        // Check custom sounds directory
        for ext in extensions {
            let customURL = customSoundsDirectory
                .appendingPathComponent(soundName)
                .appendingPathExtension(ext)
            if FileManager.default.fileExists(atPath: customURL.path) {
                return customURL
            }
        }

        return nil
    }

    private func playAudio(from url: URL) {
        do {
            // Configure audio session for macOS
            #if os(macOS)
            // On macOS, AVAudioSession is not available, so we just create and play
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()

            // Keep strong reference to prevent deallocation
            self.audioPlayer = player
            #else
            // iOS audio session configuration
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)

            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
            #endif
        } catch {
            print("Failed to play sound: \(error.localizedDescription)")
        }
    }
}
