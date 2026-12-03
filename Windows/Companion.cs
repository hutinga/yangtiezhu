using System;
using System.Collections.Generic;
using System.IO;
using System.Web.Script.Serialization;
using System.Windows.Media.Imaging;

namespace Yangtiezhu {
    internal sealed class Companion {
        public string id { get; set; }
        public string title { get; set; }

        static readonly string Resources = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Resources");
        internal static readonly Companion[] All = new JavaScriptSerializer().Deserialize<Companion[]>(
            File.ReadAllText(Path.Combine(Resources, "companions.json")));

        internal BitmapImage Frame(string name, int width) {
            string folder = id == "bobtail" ? Resources : Path.Combine(Resources, "companions", id);
            var image = new BitmapImage();
            using (var stream = File.OpenRead(Path.Combine(folder, name + ".png"))) {
                image.BeginInit();
                image.CacheOption = BitmapCacheOption.OnLoad;
                image.DecodePixelWidth = width;
                image.StreamSource = stream;
                image.EndInit();
            }
            image.Freeze();
            return image;
        }

        internal Dictionary<string,BitmapImage> Load() {
            var frames = new Dictionary<string,BitmapImage>();
            foreach (string name in new[] {"seated","blinking","snack","wash","yarn","sleep"})
                frames.Add(name, Frame(name, 360));
            foreach (string animation in new[] {"walk","hunt"}) {
                int steps = animation == "walk" ? 3 : 5;
                for (int pose = 0; pose < 8; pose++) {
                    for (int sub = 0; sub < steps; sub++) {
                        string key = animation + pose + (sub == 0 ? "" : "-" + sub);
                        frames.Add(key, Frame(key, 360));
                    }
                }
            }
            return frames;
        }
    }
}
