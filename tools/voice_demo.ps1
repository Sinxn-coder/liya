$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech
Add-Type -ReferencedAssemblies System.Speech -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Speech.Synthesis;
public class LiyaExample {
    public static void Bake(string dest) {
        using (var synth = new SpeechSynthesizer()) {
            var events = new List<string>();
            synth.SelectVoiceByHints(VoiceGender.Female);
            synth.VisemeReached += (sender,e) => {
                events.Add(String.Format(System.Globalization.CultureInfo.InvariantCulture,
                    "[{0:F4},{1},{2:F4}]", e.AudioPosition.TotalSeconds,e.Viseme,e.Duration.TotalSeconds));
            };
            synth.SetOutputToWaveFile(dest+".wav");
            synth.Speak("Hi, I'm Liya. Let's move slowly, then pick up the pace. Can you see my fingers?");
            synth.SetOutputToNull();
            if (events.Count<4) throw new InvalidOperationException("Missing viseme events");
            System.IO.File.WriteAllText(dest+".json","["+String.Join(",",events)+"]");
            Console.WriteLine(synth.Voice.Name+" events "+events.Count);
        }
    }
}
'@
[LiyaExample]::Bake((Join-Path $PSScriptRoot '..\.local\world\lab-voice'))
