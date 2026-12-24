// One local, opt-in English phrase. Only a vocabulary index leaves this process.
using System;
using System.Globalization;
using System.IO;
using System.Speech.Recognition;
using System.Speech.Synthesis;

internal static class RoomSpeech
{
    private static int Main(string[] args)
    {
        if (args.Length < 2 || args.Length > 180 ||
            (args[0] != "--listen" && args[0] != "--check")) return 1;
        string[] phrases = new string[args.Length - 1];
        Array.Copy(args, 1, phrases, 0, phrases.Length);
        try
        {
            var english = CultureInfo.GetCultureInfo("en-US");
            using (var recognizer = new SpeechRecognitionEngine(english))
            using (var sample = new MemoryStream())
            {
                var words = new GrammarBuilder { Culture = english };
                words.Append("Liya", 0, 1);
                words.Append(new Choices(phrases));
                words.Append("please", 0, 1);
                recognizer.LoadGrammar(new Grammar(words));
                recognizer.InitialSilenceTimeout = TimeSpan.FromSeconds(5);
                recognizer.BabbleTimeout = TimeSpan.FromSeconds(3);
                if (args[0] == "--check")
                {
                    // Exercise the real acoustic recognizer without a microphone.
                    using (var synth = new SpeechSynthesizer())
                    {
                        synth.SetOutputToWaveStream(sample);
                        synth.Speak("walk to the bed");
                        synth.SetOutputToNull();
                    }
                    sample.Position = 0;
                    recognizer.SetInputToWaveStream(sample);
                }
                else recognizer.SetInputToDefaultAudioDevice();
                RecognitionResult result = recognizer.Recognize();
                if (result == null || result.Confidence < .62f) return 2;
                string text = result.Text.ToLowerInvariant();
                if (text.StartsWith("liya ")) text = text.Substring(5);
                if (text.EndsWith(" please")) text = text.Substring(0, text.Length - 7);
                int index = Array.IndexOf(phrases, text);
                return index < 0 ? 2 : 32 + index;
            }
        }
        catch (Exception) { return 3; }
    }
}
