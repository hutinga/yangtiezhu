using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

namespace Yangtiezhu {
    internal sealed class DesktopPet : Window {
        const double CatWidth=172, Floor=174;
        Dictionary<string,BitmapImage> art;
        internal Companion Selected { get; private set; }
        readonly Stopwatch clock=Stopwatch.StartNew();
        readonly Random random=new Random();
        readonly DispatcherTimer timer=new DispatcherTimer();
        readonly Canvas canvas=new Canvas();
        readonly Image cat=new Image { Width=CatWidth, Height=128, Stretch=Stretch.Uniform, VerticalAlignment=VerticalAlignment.Bottom };
        readonly ScaleTransform mirror=new ScaleTransform(-1,1);
        readonly TextBlock words=Text("",12), rates=Text("↓ …     ↑ …",12);
        readonly Border bubble, meterBadge, box;
        readonly Ellipse orb=new Ellipse {Width=18,Height=18,Fill=Brushes.LightCyan,Stroke=Brushes.White,Opacity=.85};
        readonly Window meterWindow=new Window();
        readonly Meter meter=new Meter();
        readonly Care care;
        readonly bool smoke;
        readonly List<string> recent=new List<string>();
        readonly Queue<Beat> queue=new Queue<Beat>();
        List<Beat> reaction;
        Director director;
        CancellationTokenSource request;
        bool autoAI, sceneActive, nearBefore, menuOpen, dialogOpen, right=true, stopping;
        double start, duration=2, baseX, baseY, targetX, lastX, phase, frameNow, measured=-5, wordsUntil, nextAI=12, nextVisit, visitStart;
        double leftBound,topBound,rightBound,bottomBound, dpi=1;
        string move="sit",screenId="";
        Forms.NotifyIcon tray;
        Window visit;
        Image visitCat;
        double peek, knockUntil;
        MenuItem roamItem, secondaryItem, visitsItem, autoItem;
        internal string RateText {get{return rates.Text;}}
        internal string ActivePose {get{return move;}}
        internal bool VisitVisible {get{return visit!=null;}}
        internal int SpriteCount {get{return art.Count;}}
        static TextBlock Text(string text,double size) {
            return new TextBlock{Text=text,FontSize=size,Foreground=Brushes.White,TextWrapping=TextWrapping.Wrap,FontFamily=new FontFamily("Microsoft YaHei UI")};
        }
        static Border Badge(UIElement child) {
            return new Border{Child=child,Padding=new Thickness(9,4,9,4),CornerRadius=new CornerRadius(8),Background=new SolidColorBrush(Color.FromArgb(235,45,47,52))};
        }
        static void Overlay(Window w,string title) {
            w.Title=title;w.WindowStyle=WindowStyle.None;w.ResizeMode=ResizeMode.NoResize;
            w.AllowsTransparency=true;w.Background=Brushes.Transparent;w.Topmost=true;
            w.ShowInTaskbar=false;w.ShowActivated=false;w.WindowStartupLocation=WindowStartupLocation.Manual;
        }
        internal DesktopPet(bool testing) {
            smoke=testing;care=testing?new Care():Care.Load();
            Overlay(this,"杨铁柱");Width=230;Height=188;Content=canvas;
            SelectCompanion(Companion.All.FirstOrDefault(p=>p.id==care.CompanionId) ?? Companion.All[0], false);
            cat.RenderTransformOrigin=new Point(.5,.5);cat.RenderTransform=mirror;
            RenderOptions.SetBitmapScalingMode(cat,BitmapScalingMode.HighQuality);
            canvas.Children.Add(cat);Canvas.SetLeft(cat,26);Canvas.SetTop(cat,Floor-cat.Height);
            cat.Source=art["seated"];
            box=new Border {Width=112,Height=42,CornerRadius=new CornerRadius(3),Background=Brushes.BurlyWood,BorderBrush=Brushes.SaddleBrown,BorderThickness=new Thickness(2),
                Child=new Border{Width=14,Background=Brushes.Wheat,HorizontalAlignment=HorizontalAlignment.Center}};
            canvas.Children.Add(box); Canvas.SetLeft(box,58);Canvas.SetTop(box,Floor-36);
            canvas.Children.Add(orb);box.Visibility=orb.Visibility=Visibility.Collapsed;
            bubble=Badge(words);bubble.MaxWidth=222;bubble.Visibility=Visibility.Collapsed;canvas.Children.Add(bubble);
            Canvas.SetLeft(bubble,3);Canvas.SetTop(bubble,0);
            Overlay(meterWindow,"杨铁柱 · 实时网速");meterWindow.SizeToContent=SizeToContent.WidthAndHeight;
            rates.TextWrapping=TextWrapping.NoWrap;meterBadge=Badge(rates);meterWindow.Content=meterBadge;
            ContextMenu=CreateMenu();meterBadge.ContextMenu=ContextMenu;
            cat.MouseLeftButtonDown+=delegate {Manual("purr",3,"呼噜噜……");care.Bond=Math.Min(9999,care.Bond+1);Save();};
            box.MouseLeftButtonDown+=delegate{knockUntil=Now+2;Say("你找到我了。",2);};
            orb.MouseLeftButtonDown+=delegate {orb.Visibility=Visibility.Hidden;knockUntil=Now+.6;Say("这颗算你的。",1.2);};
            Loaded+=delegate{
                Place(true);meterWindow.Show();StartMove(new Beat {pose="sit",seconds=2},false);
                nextVisit=Now+1500;timer.Interval=TimeSpan.FromMilliseconds(33);timer.Tick+=delegate{Tick();};timer.Start();
                if(!smoke) StartTray();
            };
            Closed+=delegate {stopping=true;timer.Stop();CancelAI();if(director!=null)director.Dispose();CloseVisit();meterWindow.Close();if(tray!=null){tray.Visible=false;tray.Dispose();}Save();};
        }
        double Now {get{return clock.Elapsed.TotalSeconds;}}
        void Save(){if(!smoke)care.Save();}
        static double Clamp(double n,double low,double high){return Math.Min(high,Math.Max(low,n));}
        static double Ease(double t){t=Clamp(t,0,1);return t*t*(3-2*t);}
        void StartTray() {
            tray=new Forms.NotifyIcon { Text="杨铁柱 · 桌宠",Icon=System.Drawing.Icon.ExtractAssociatedIcon(System.Reflection.Assembly.GetExecutingAssembly().Location)};
            var menu=new Forms.ContextMenuStrip();
            menu.Items.Add("找到杨铁柱",null,delegate{Place(true);Show();});
            menu.Items.Add("退出",null,delegate{Close();});tray.ContextMenuStrip=menu;
            tray.DoubleClick+=delegate{Place(true);Show();};tray.Visible=true;
        }
        MenuItem Item(ItemsControl menu,string name,Action action) {
            var item=new MenuItem {Header=name};item.Click+=delegate{action();};menu.Items.Add(item);return item;
        }
        internal void SelectCompanion(Companion choice, bool persist) {
            if (choice == Selected) return;
            var frames = choice.Load();
            art = frames;
            Selected = choice;
            care.CompanionId = choice.id;
            cat.Source = art["seated"];
            if (persist) Save();
        }

        ContextMenu CreateMenu() {
            var menu=new ContextMenu();
            menu.Opened+=delegate{menuOpen=true;roamItem.IsChecked=care.Roam;secondaryItem.IsChecked=care.Secondary;visitsItem.IsChecked=care.Visits;autoItem.IsChecked=autoAI;};
            menu.Closed+=delegate{menuOpen=false;};
            var companions = new MenuItem {Header="更换宠物"};
            menu.Items.Add(companions);
            foreach (var choice in Companion.All) {
                var option = Item(companions, choice.title, delegate {
                    try { SelectCompanion(choice, true); }
                    catch (IOException) { Say("宠物图片缺失，请重新安装完整的安装包。", 4); }
                });
                option.Icon = new Image {Source=choice.Frame("seated", 42), Width=34, Height=28};
                companions.SubmenuOpened += delegate { option.IsChecked = Selected == choice; };
            }
            Item(menu,"摸摸头",delegate{Manual("purr",3,"呼噜噜……");care.Bond=Math.Min(9999,care.Bond+1);Save();});
            Item(menu,"钓一条鱼",delegate{care.Fish=Math.Min(99,care.Fish+1);Manual("tap",2,"鱼篓里有 "+care.Fish+" 条鱼。");Save();});
            Item(menu,"喂小鱼",delegate{if(care.Fish==0){Say("鱼篓空啦，去钓一条吧。",3);return;}care.Fish--;Manual("eat",4,"啊呜！");Save();});
            Item(menu,"洗脸",delegate{Manual("groom",4,"");});
            Item(menu,"打个盹",delegate{Manual("nap",20,"呼……");});
            var toys=new MenuItem {Header="玩具盒"};menu.Items.Add(toys);
            Item(toys,"纸箱躲猫猫",delegate{Manual("box",20,"嘘……");});
            Item(toys,"戳网速泡泡",delegate{Manual("bubbles",20,"");});
            Item(toys,"扑毛线球",delegate{Manual("yarn",8,"");});
            menu.Items.Add(new Separator());
            Item(menu,"和杨铁柱说话…",Talk);
            Item(menu,"AI 设置…",Configure);
            autoItem=Item(menu,"AI 自主陪伴",delegate{
                if(director==null)Configure();
                if(director!=null){autoAI=!autoAI;CancelAI();nextAI=Now+3;}
            });
            menu.Items.Add(new Separator());
            roamItem=Item(menu,"自由散步",delegate{care.Roam=!care.Roam;Manual("sit",1,"");Save();});
            secondaryItem=Item(menu,"副屏优先",delegate{care.Secondary=!care.Secondary;Place(true);Save();});
            Item(menu,"立即全屏出场",ShowVisit);
            visitsItem=Item(menu,"每 25 分钟全屏出场",delegate{care.Visits=!care.Visits;nextVisit=Now+1500;Save();});
            Item(menu,"退出杨铁柱",Close);
            return menu;
        }
        void Configure() {
            dialogOpen=true;
            try {
                Director fresh;
                if(!Dialogs.Edit(director,out fresh))return;
                CancelAI();autoAI=false;
                if(director!=null)director.Dispose();
                director=fresh;Say(fresh==null?"已断开服务":"模型已就绪",2);
            } finally {dialogOpen=false;}
        }
        void Talk() {
            if(director==null)Configure();if(director==null)return;
            dialogOpen=true;string line;
            try{line=Dialogs.Prompt();}finally{dialogOpen=false;}
            if(line!=null)Ask(line);
        }
        void CancelAI() {
            if(request!=null){request.Cancel();request=null;}
            queue.Clear();reaction=null;sceneActive=false;
        }
        async void Ask(string line) {
            if(director==null || stopping)return;
            CancelAI();var pending=new CancellationTokenSource();request=pending;
            if(line!=null)Say("我听着呢……",5);
            try {
                var context=new {companion=Selected.title,utterance=line,activity=move,fish=care.Fish,bond=care.Bond,pointer=Near()?"近":"远",recent=recent.ToArray()};
                var scene=await director.Decide(context,pending.Token);
                if(request!=pending || stopping)return;
                sceneActive=true;reaction=scene.onNear;nearBefore=Near();
                foreach(var b in scene.body)queue.Enqueue(b);
                StartMove(queue.Dequeue(),true);nextAI=Now+random.Next(65,145);
            } catch(Exception) {if(request==pending&&!stopping){if(line!=null)Say("模型暂未回应，请检查 AI 设置后重试。",5);nextAI=Now+180;}}
            finally {if(request==pending)request=null;pending.Dispose();}
        }
        void Place(bool force) {
            var screens=Forms.Screen.AllScreens;
            var screen=care.Secondary?screens.FirstOrDefault(s=>!s.Primary):null;
            screen=screen??Forms.Screen.PrimaryScreen;
            var source=PresentationSource.FromVisual(this);
            if(source!=null) dpi=source.CompositionTarget.TransformToDevice.M11;
            var r=screen.WorkingArea;
            leftBound=r.Left/dpi;topBound=r.Top/dpi;rightBound=Math.Max(leftBound,r.Right/dpi-Width);bottomBound=Math.Max(topBound,r.Bottom/dpi-Height);
            if(force||screenId!=screen.DeviceName) {
                Left=(leftBound+rightBound)/2;Top=topBound+(bottomBound-topBound)*.72;
                baseX=lastX=Left;baseY=Top;targetX=Left;
            }
            screenId=screen.DeviceName;
            Left=Clamp(Left,leftBound,rightBound);Top=Clamp(Top,topBound,bottomBound);
            meterWindow.Left=r.Right/dpi-Math.Max(160,meterWindow.ActualWidth)-12;meterWindow.Top=topBound+12;
        }
        bool Near() {
            var p=Forms.Cursor.Position;
            return Math.Abs(p.X/dpi-Left-Width/2)<115 && Math.Abs(p.Y/dpi-Top-Floor+55)<95;
        }
        void Say(string line,double length) {
            words.Text=line??"";wordsUntil=Now+length;bubble.Visibility=words.Text.Length>0?Visibility.Visible:Visibility.Collapsed;
        }
        internal void Manual(string pose,double seconds,string line) {
            CancelAI();StartMove(new Beat {pose=pose,seconds=seconds,say=line},false);nextAI=Now+75;
        }
        void StartMove(Beat b,bool directed) {
            move=b.pose;duration=b.seconds;start=Now;baseX=lastX=Left;baseY=Top;
            if(move=="stride" || move=="creep" || move=="hop") {
                if(!directed)right=(rightBound-baseX>CatWidth&&random.Next(2)==0)||baseX-leftBound<CatWidth;
                targetX=care.Roam?Clamp(baseX+(right?1:-1)*b.travel*CatWidth,leftBound,rightBound):baseX;
            }else targetX=baseX;
            if(directed){recent.Add(move);if(recent.Count>8)recent.RemoveAt(0);}
            peek=0;knockUntil=0;Say(b.say,Math.Min(5,duration));
            box.Visibility=move=="box"?Visibility.Visible:Visibility.Collapsed;
            orb.Visibility=move=="bubbles"?Visibility.Visible:Visibility.Collapsed;
        }
        void Idle() {
            var list=care.Roam?new[]{"stride","creep","listen","sit","groom","peek","hop"}:new[]{"sit","listen","peek","groom"};
            string next=list[random.Next(list.Length)];
            StartMove(new Beat{pose=next,seconds=next=="hop"?.8:2+random.NextDouble()*4,travel=.5+random.NextDouble()*1.3},false);
        }
        internal void Tick() {
            double now=Now,dt=Math.Min(.15,now-frameNow);frameNow=now;
            if(now-measured>=1){
                measured=now;meter.Sample(now);
                rates.Text=meter.Ready?"↓ "+Meter.Rate(meter.Download)+"     ↑ "+Meter.Rate(meter.Upload):"↓ …     ↑ …";
                Place(false);
            }
            if(visit!=null){if(now-visitStart>=8)CloseVisit();else visitCat.Source=art[(now-visitStart<4)?"hunt"+(int)((now-visitStart)*2)%8:"seated"];return;}
            if(menuOpen||dialogOpen){start+=dt;return;}
            if(!smoke && care.Visits && now>=nextVisit){ShowVisit();return;}
            if(now>=wordsUntil)bubble.Visibility=Visibility.Collapsed;
            bool near=Near();
            if(sceneActive && !nearBefore && near && reaction!=null && reaction.Count>0){
                queue.Clear();foreach(var b in reaction)queue.Enqueue(b);reaction=null;StartMove(queue.Dequeue(),true);
            }
            nearBefore=near;
            if(now-start>=duration){
                if(queue.Count>0) StartMove(queue.Dequeue(),true);
                else {sceneActive=false;reaction=null;Idle();}
            }
            if(!smoke && autoAI && !sceneActive && request==null && now>=nextAI && move!="nap" && !IsUserAway())Ask(null);
            double u=Clamp((now-start)/duration,0,1),pulse=Math.Sin(Math.PI*u);
            double x=baseX+(targetX-baseX)*Ease(u), jump=0, dip=0;
            string sprite="seated";int pose=-1;
            phase+=Math.Abs(x-lastX)*24/100;lastX=x;
            switch(move) {
                case "creep":case "stride":
                    int index=(int)(phase%24);sprite="walk"+index/3+(index%3==0?"":"-"+index%3);
                    dip=move=="creep"?4*pulse:0;break;
                case "hop":jump=48*pulse;pose=u<.2?3:u<.78?4:5;break;
                case "coil":pose=3;dip=7*pulse;break;
                case "tap":pose=6;break;
                case "listen":pose=0;break;
                case "peek":pose=1;break;
                case "peer":pose=7;break;
                case "nap":sprite="sleep";break;
                case "groom":sprite="wash";dip=2*Math.Sin(now*4);break;
                case "eat":sprite="snack";break;
                case "purr":sprite="blinking";dip=1.5*Math.Sin(now*8);break;
                case "yarn":sprite="yarn";jump=6*Math.Abs(Math.Sin(now*3));break;
                case "box":
                    double reveal=now<knockUntil?1:near?.12:.85+.12*Math.Sin(now*2);
                    peek+=(reveal-peek)*(1-Math.Exp(-dt*6));pose=1;dip=57-45*peek;break;
                case "bubbles":
                    double flow=Math.Min(1,Math.Log10(1+meter.Download/2000)/4);
                    double cycle=(now-start)*(.45+flow*.7),f=cycle-Math.Floor(cycle);
                    orb.Visibility=now<knockUntil||f>.87?Visibility.Hidden:Visibility.Visible;
                    Canvas.SetLeft(orb,146+30*Math.Sin(cycle*2));Canvas.SetTop(orb,146-81*f);
                    jump=f>.55&&f<.95?25*Math.Sin(Math.PI*(f-.55)/.4):0;pose=jump>4?4:2;break;
                default: if(now%5<.13)sprite="blinking";break;
            }
            if(pose>=0){int a=(int)Math.Round(2+2*Math.Sin(now*2.2));sprite="hunt"+pose+(a>0?"-"+a:"");}
            cat.Source=art[sprite];mirror.ScaleX=right?-1:1;
            cat.Clip=move=="box"?new RectangleGeometry(new Rect(0,0,CatWidth,Math.Max(10,128-36-dip))):null;
            Canvas.SetTop(cat,Floor-cat.Height+dip-jump);
            Left=Clamp(x,leftBound,rightBound);Top=Clamp(baseY,topBound,bottomBound);
        }
        [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)]
        struct LastInput {public uint size,time;}
        [System.Runtime.InteropServices.DllImport("user32.dll")]static extern bool GetLastInputInfo(ref LastInput info);
        static bool IsUserAway() {var i=new LastInput{size=8};return GetLastInputInfo(ref i)&&unchecked((uint)Environment.TickCount-i.time)>300000;}
        internal void ShowVisit() {
            if(visit!=null)return;
            var screen=Forms.Screen.AllScreens.FirstOrDefault(s=>s.DeviceName==screenId)??Forms.Screen.PrimaryScreen;
            var r=screen.Bounds;visit=new Window();Overlay(visit,"杨铁柱来啦");
            visit.Left=r.Left/dpi;visit.Top=r.Top/dpi;visit.Width=r.Width/dpi;visit.Height=r.Height/dpi;
            var grid=new Grid {Background=new SolidColorBrush(Color.FromArgb(205,24,28,35))};
            visitCat=new Image {Source=art["hunt0"],Width=visit.Width*.65,Height=visit.Height*.65,Stretch=Stretch.Uniform};
            grid.Children.Add(visitCat);var hint=Text("点一下，送杨铁柱回去",18);hint.HorizontalAlignment=HorizontalAlignment.Center;hint.VerticalAlignment=VerticalAlignment.Bottom;
            hint.Margin=new Thickness(0,0,0,30);grid.Children.Add(hint);visit.Content=grid;
            visit.MouseLeftButtonDown+=delegate{CloseVisit();};visitStart=Now;visit.Show();
        }
        internal void CloseVisit() {if(visit!=null){var w=visit;visit=null;w.Close();}nextVisit=Now+1500;}
    }
}
