using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net.NetworkInformation;
using System.Web.Script.Serialization;

namespace Yangtiezhu {
    internal sealed class Counter {
        internal long Down, Up;
        internal Counter(long down, long up) { Down = down; Up = up; }
    }

    internal sealed class Meter {
        Dictionary<string, Counter> previous = new Dictionary<string, Counter>();
        double last = -1;
        internal double Download, Upload;
        internal bool Ready;
        internal void Sample(double now) {
            var sample = new Dictionary<string, Counter>();
            try {
                foreach (var adapter in NetworkInterface.GetAllNetworkInterfaces()) {
                    if (adapter.OperationalStatus != OperationalStatus.Up ||
                        adapter.NetworkInterfaceType == NetworkInterfaceType.Loopback ||
                        adapter.NetworkInterfaceType == NetworkInterfaceType.Tunnel) continue;
                    try {
                        var s = adapter.GetIPStatistics();
                        sample[adapter.Id] = new Counter(s.BytesReceived, s.BytesSent);
                    } catch (NetworkInformationException) { }
                }
            } catch (NetworkInformationException) { }
            Update(now, sample);
        }
        internal void Update(double now, Dictionary<string, Counter> sample) {
            double dt = now - last;
            Download = Upload = 0; Ready = false;
            if (last >= 0 && dt > 0 && dt < 8) {
                foreach (var item in sample) {
                    Counter old;
                    if (!previous.TryGetValue(item.Key, out old)) continue;
                    Ready = true;
                    if (item.Value.Down >= old.Down) Download += (item.Value.Down - old.Down) / dt;
                    if (item.Value.Up >= old.Up) Upload += (item.Value.Up - old.Up) / dt;
                }
            }
            last = now; previous = sample;
        }
        internal static string Rate(double n) {
            string[] units = { "B/s", "KB/s", "MB/s", "GB/s", "TB/s" };
            int i = 0;
            while (n >= 1000 && i < units.Length-1) { n /= 1000; i++; }
            return n.ToString(i > 0 && n < 100 ? "0.0" : "0") + " " + units[i];
        }
    }

    public sealed class Care {
        public string CompanionId {get;set;}
        public int Fish {get;set;}
        public int Bond {get;set;}
        public bool Roam {get;set;}
        public bool Secondary {get;set;}
        public bool Visits {get;set;}
        public Care() { Fish = 2; Roam = Secondary = Visits = true; }
        static string FilePath {get {return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Yangtiezhu", "pet.json");}}
        public static Care Load() {
            try {
                var file = new FileInfo(FilePath);
                if (file.Exists && file.Length <= 4096) {
                    var c = new JavaScriptSerializer().Deserialize<Care>(File.ReadAllText(file.FullName));
                    if (c != null) { c.Fish=Math.Max(0,Math.Min(99,c.Fish)); c.Bond=Math.Max(0,Math.Min(9999,c.Bond)); return c; }
                }
            } catch (Exception e) { if (!(e is IOException || e is UnauthorizedAccessException || e is InvalidOperationException || e is ArgumentException || e is FormatException || e is OverflowException)) throw; }
            return new Care();
        }
        public void Save() {
            var path=FilePath;
            try {
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                File.WriteAllText(path+".tmp",new JavaScriptSerializer().Serialize(this));
                if (File.Exists(path)) File.Replace(path+".tmp",path,null);
                else File.Move(path+".tmp",path);
            } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }
    }
}
