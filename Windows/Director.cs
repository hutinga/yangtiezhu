using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace Yangtiezhu {
    public sealed class Beat {
        public string pose { get; set; }
        public double seconds { get; set; }
        public double travel { get; set; }
        public string say { get; set; }
    }
    public sealed class Scene {
        public List<Beat> body { get; set; }
        public List<Beat> onNear { get; set; }
    }
    internal sealed class Director : IDisposable {
        internal static readonly HashSet<string> Poses = new HashSet<string> {
            "listen","peek","creep","coil","hop","tap","peer","stride","groom","nap","sit","purr","yarn","box","bubbles"
        };
        const string Instruction = "你是桌宠杨铁柱。根据 companion 指定的物种选择动作与口吻。按当下状态、最近姿态和主人原话即兴安排身体动作，安静时少说话。" +
          "输出 JSON 对象，body 为 1 至 8 个动作，onNear 可选，表示鼠标靠近时换成的 1 至 5 个动作。" +
          "每项含 pose、seconds（0.4 至 8）、travel（-1 至 1.5 个身长，负数后退）、say（简短中文，可为空）。" +
          "pose 只可选 listen 凝神、peek 探头、creep 潜行、coil 蓄力、hop 跳、tap 伸爪、peer 回看、stride 迈步、groom 洗脸、nap 打盹、sit 坐、purr 呼噜、yarn 玩毛线、box 藏纸箱、bubbles 戳泡泡。" +
          "变化起手姿态，选一个当下想做的小动作接下去。不要声称能看到桌面、窗口内容或文件。";
        readonly HttpClient client;
        readonly JavaScriptSerializer json = new JavaScriptSerializer { MaxJsonLength = 100000, RecursionLimit = 24 };
        internal readonly Uri Endpoint;
        internal readonly string Model;
        readonly string key;
        internal Director(string address,string model,string secret) {
            Uri uri;
            if (!Uri.TryCreate(address.Trim(),UriKind.Absolute,out uri) || uri.AbsolutePath=="/" ||
                uri.UserInfo.Length!=0 || uri.Query.Length!=0 || uri.Fragment.Length!=0 ||
                !(uri.Scheme=="https" || (uri.Scheme=="http" && (uri.Host=="localhost" || uri.Host=="127.0.0.1" || uri.Host=="[::1]"))))
                throw new ArgumentException("请填写完整的 HTTPS 聊天接口。本机回环地址也支持 HTTP。");
            if (string.IsNullOrWhiteSpace(model) || model.Length>256) throw new ArgumentException("请填写有效的模型名称。");
            if (secret.IndexOfAny(new char[]{'\r','\n'})>=0) throw new ArgumentException("密钥只能占一行。");
            Endpoint=uri; Model=model.Trim(); key=secret.Trim();
            client=new HttpClient(new HttpClientHandler {AllowAutoRedirect=false,UseCookies=false,UseDefaultCredentials=false});
            client.MaxResponseContentBufferSize=150000;
            client.Timeout=TimeSpan.FromSeconds(40);
        }
        static void Validate(List<Beat> list,int max) {
            if (list==null || list.Count==0 || list.Count>max) throw new InvalidDataException();
            foreach (var b in list) {
                if (b==null || !Poses.Contains(b.pose) || double.IsNaN(b.seconds) || double.IsInfinity(b.seconds) ||
                    double.IsNaN(b.travel) || double.IsInfinity(b.travel)) throw new InvalidDataException();
                b.seconds=Math.Max(0.4,Math.Min(b.pose=="hop"?1.1:8,b.seconds));
                b.travel=Math.Max(-1,Math.Min(1.5,b.travel));
                b.say=(b.say??"").Replace('\r',' ').Replace('\n',' ');
                if (b.say.Length>48) b.say=b.say.Substring(0,48);
            }
        }
        internal Scene Decode(string text) {
            var scene=json.Deserialize<Scene>(text);
            if(scene==null) throw new InvalidDataException();
            Validate(scene.body,8);
            if(scene.onNear!=null && scene.onNear.Count>0) Validate(scene.onNear,5);
            return scene;
        }
        internal async Task<Scene> Decide(object context,CancellationToken token) {
            var payload=new {model=Model,stream=false,max_tokens=1200,response_format=new {type="json_object"},
                messages=new[]{new {role="system",content=Instruction},new {role="user",content=json.Serialize(context)}}};
            using(var req=new HttpRequestMessage(HttpMethod.Post,Endpoint)) {
                if(key.Length>0) req.Headers.Authorization=new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer",key);
                req.Content=new StringContent(json.Serialize(payload),Encoding.UTF8,"application/json");
                using(var res=await client.SendAsync(req,token)) {
                    res.EnsureSuccessStatusCode();
                    var obj=json.Deserialize<Reply>(await res.Content.ReadAsStringAsync());
                    if(obj==null || obj.choices==null || obj.choices.Length==0 || obj.choices[0].message==null) throw new InvalidDataException();
                    return Decode(obj.choices[0].message.content);
                }
            }
        }
        public sealed class Reply {public Choice[] choices {get;set;}}
        public sealed class Choice {public Message message {get;set;}}
        public sealed class Message {public string content {get;set;}}
        public void Dispose(){client.Dispose();}
    }
}
