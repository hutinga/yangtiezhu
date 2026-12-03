using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

[assembly: AssemblyTitle("杨铁柱")]
[assembly: AssemblyProduct("yangtiezhu")]
[assembly: AssemblyCompany("yangtiezhu contributors")]
[assembly: AssemblyVersion("0.3.0.0")]

namespace Yangtiezhu {
    internal static class Program {
        [STAThread]
        static int Main(string[] args) {
            bool test=Array.IndexOf(args,"--self-test")>=0;
            bool owner;
            using(var instance=new Mutex(true,test?null:@"Local\Yangtiezhu.DesktopCat",out owner)) {
                if(!owner&&!test)return 0;
                try {
                    ServicePointManager.SecurityProtocol=SecurityProtocolType.SystemDefault;
                    var app=new Application {ShutdownMode=ShutdownMode.OnExplicitShutdown};
                    var pet=new DesktopPet(test);
                    pet.Closed+=delegate{if(!test)app.Shutdown();};
                    if(test) pet.Loaded+=delegate{pet.Dispatcher.BeginInvoke(new Action(async delegate {
                        int exit=0;
                        try{await Smoke.Run(pet);}catch(Exception e){Console.Error.WriteLine(e);exit=1;}
                        pet.Close();app.Shutdown(exit);
                    }),DispatcherPriority.ApplicationIdle);};
                    return app.Run(pet);
                } catch(Exception e) {
                    if(test) Console.Error.WriteLine(e);
                    else MessageBox.Show("请完整解压 ZIP 后运行，确认 Resources 文件夹位于程序旁边。","杨铁柱无法启动");
                    return 1;
                }
            }
        }
    }

    internal static class Smoke {
        static void Check(bool ok,string message){if(!ok)throw new InvalidOperationException(message);}
        internal static async Task Run(DesktopPet pet) {
            var m=new Meter();
            m.Update(1,new Dictionary<string,Counter>{{"a",new Counter(100,20)}});
            m.Update(3,new Dictionary<string,Counter>{{"a",new Counter(2100,420)},{"b",new Counter(900000,900)}});
            Check(m.Ready&&m.Download==1000&&m.Upload==200,"rate or new-adapter baseline");
            m.Update(4,new Dictionary<string,Counter>{{"a",new Counter(12,0)}});
            Check(m.Download==0&&m.Upload==0,"counter reset");
            Check(pet.IsVisible&&pet.SpriteCount==70,"native window or sprite set");
            foreach(var choice in Companion.All) {
                pet.SelectCompanion(choice,false);
                Check(pet.Selected==choice && pet.SpriteCount==70,"companion frame set");
                pet.Manual("stride",2,"");pet.Tick();
                pet.ShowVisit();pet.CloseVisit();
            }
            pet.SelectCompanion(Companion.All[0],false);
            foreach(string pose in new[]{"stride","hop","box","bubbles","groom","nap"}) {
                pet.Manual(pose,2,"");pet.Tick();
                Check(pet.ActivePose==pose,"pose transition");
            }
            var bitmap=new RenderTargetBitmap(230,188,96,96,PixelFormats.Pbgra32);
            pet.UpdateLayout();bitmap.Render(pet);
            byte[] pixels=new byte[230*188*4];bitmap.CopyPixels(pixels,230*4,0);
            Check(Array.Exists(pixels,b=>b!=0),"transparent render");
            var png=new PngBitmapEncoder();png.Frames.Add(BitmapFrame.Create(bitmap));
            using(var preview=File.Create(Path.Combine(Path.GetTempPath(),"yangtiezhu-smoke-preview.png")))png.Save(preview);
            pet.ShowVisit();Check(pet.VisitVisible,"fullscreen open");pet.CloseVisit();Check(!pet.VisitVisible,"fullscreen close");
            await Task.Delay(1200);pet.Tick();Check(pet.RateText.Contains("↓")&&pet.RateText.Contains("↑"),"meter label");
            bool rejected=false;
            try {using(new Director("http://example.org/chat","demo","")){} }catch(ArgumentException){rejected=true;}
            Check(rejected,"non-local HTTP should be rejected");
            var server=new TcpListener(IPAddress.Loopback,0);
            server.Start();
            try {
                int port=((IPEndPoint)server.LocalEndpoint).Port;
                string testToken=Guid.NewGuid().ToString("N");
                var reply=Task.Run(async delegate {
                    using(var client=await server.AcceptTcpClientAsync())
                    using(var stream=client.GetStream())
                    {
                        var header=new StringBuilder();
                        while (header.Length<8192) {
                            int next=stream.ReadByte(); if(next<0)throw new EndOfStreamException();
                            header.Append((char)next);
                            if(next==10 && header.ToString().EndsWith("\r\n\r\n",StringComparison.Ordinal))break;
                        }
                        var lines=header.ToString().Split(new[]{"\r\n"},StringSplitOptions.RemoveEmptyEntries);
                        int size=0;bool auth=false,expectsContinue=false;
                        foreach(var line in lines) {
                            if(line.Equals("Expect: 100-continue",StringComparison.OrdinalIgnoreCase))expectsContinue=true;
                            if(line.StartsWith("Content-Length:",StringComparison.OrdinalIgnoreCase))size=int.Parse(line.Substring(15));
                            if(line=="Authorization: Bearer "+testToken)auth=true;
                        }
                        Check(auth && size>0,"request headers");
                        Check(size<30000,"test request size");
                        if(expectsContinue) {
                            byte[] ack=Encoding.ASCII.GetBytes("HTTP/1.1 100 Continue\r\n\r\n");
                            await stream.WriteAsync(ack,0,ack.Length);
                        }
                        byte[] data=new byte[size];int pos=0;
                        while(pos<data.Length){
                            int count=await stream.ReadAsync(data,pos,data.Length-pos);
                            if(count==0)throw new EndOfStreamException();pos+=count;
                        }
                        Check(Encoding.UTF8.GetString(data).Contains("\"model\":\"demo\""),"test request model");
                        var content="{\"choices\":[{\"message\":{\"content\":\"{\\\"body\\\":[{\\\"pose\\\":\\\"hop\\\",\\\"seconds\\\":0.8,\\\"travel\\\":0.5}]}\"}}]}";
                        byte[] bytes=Encoding.UTF8.GetBytes(content);
                        byte[] head=Encoding.ASCII.GetBytes("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: "+bytes.Length+"\r\nConnection: close\r\n\r\n");
                        await stream.WriteAsync(head,0,head.Length);await stream.WriteAsync(bytes,0,bytes.Length);
                    }
                });
                using(var d=new Director("http://127.0.0.1:"+port+"/chat","demo",testToken)){
                    var plan=await d.Decide(new {activity="sit"},CancellationToken.None);
                    Check(plan.body.Count==1&&plan.body[0].pose=="hop","loopback director");
                    bool invalid=false;try{d.Decode("{\"body\":[{\"pose\":\"unknown\"}]}");}catch(InvalidDataException){invalid=true;}
                    Check(invalid,"unsupported action");
                }
                await reply;
            }finally{server.Stop();}
        }
    }
}
