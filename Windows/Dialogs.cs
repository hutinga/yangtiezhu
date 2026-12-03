using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace Yangtiezhu {
    internal sealed class Dialogs {
        internal static bool Edit(Director old,out Director result) {
            Director value=null;
            var panel=new StackPanel { Margin=new Thickness(18) };
            var win=WindowFor("AI 设置",panel);
            var note=Label("服务地址、模型和密钥仅在本次运行有效。聊天或自主陪伴会向这个服务发送宠物状态和互动摘要。");
            panel.Children.Add(note);
            var url=Field(panel,"聊天接口",old==null?"":old.Endpoint.AbsoluteUri);
            url.ToolTip="https://example.org/v1/chat/completions";
            var model=Field(panel,"模型名称",old==null?"":old.Model);
            panel.Children.Add(Label("API 密钥（服务无需密钥时可留空）"));
            var key=new PasswordBox {Padding=new Thickness(5), MaxLength=4096};
            panel.Children.Add(key);
            var error=Label(""); error.Foreground=Brushes.Firebrick; panel.Children.Add(error);
            var row=new StackPanel {Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right};
            panel.Children.Add(row);
            if(old!=null) Button(row,"断开",delegate{value=null;win.DialogResult=true;});
            Button(row,"取消",delegate{win.DialogResult=false;}).IsCancel=true;
            Button(row,"使用此服务",delegate {
                try {value=new Director(url.Text,model.Text,key.Password); win.DialogResult=true;}
                catch(ArgumentException e){error.Text=e.Message;}
            }).IsDefault=true;
            win.Loaded+=delegate{url.Focus();};
            bool ok=win.ShowDialog()==true; result=value;return ok;
        }
        internal static string Prompt() {
            var panel=new StackPanel {Margin=new Thickness(18)};
            var win=WindowFor("和杨铁柱说话",panel);
            var input=Field(panel,"想让杨铁柱做什么？","");input.MaxLength=500;
            var row=new StackPanel {Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right, Margin=new Thickness(0,12,0,0)};
            panel.Children.Add(row);
            Button(row,"取消",delegate{win.DialogResult=false;}).IsCancel=true;
            var send=Button(row,"发送",delegate{win.DialogResult=true;});
            send.IsDefault=true;send.IsEnabled=false;
            input.TextChanged+=delegate{send.IsEnabled=!string.IsNullOrWhiteSpace(input.Text);};
            win.Loaded+=delegate{input.Focus();};
            return win.ShowDialog()==true ? input.Text.Trim() : null;
        }
        static Window WindowFor(string title,StackPanel content) {
            return new Window {Title=title,Content=content,Width=400,SizeToContent=SizeToContent.Height,
                ResizeMode=ResizeMode.NoResize,Topmost=true,WindowStartupLocation=WindowStartupLocation.CenterScreen};
        }
        static TextBlock Label(string text) {
            return new TextBlock {Text=text,TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,7,0,4)};
        }
        static TextBox Field(StackPanel panel,string name,string value) {
            panel.Children.Add(Label(name));
            var field=new TextBox {Text=value,Padding=new Thickness(5)};
            System.Windows.Automation.AutomationProperties.SetName(field,name);panel.Children.Add(field);return field;
        }
        static Button Button(StackPanel panel,string text,Action click) {
            var button=new Button {Content=text,Padding=new Thickness(12,5,12,5),Margin=new Thickness(5,0,0,0)};
            button.Click+=delegate{click();};panel.Children.Add(button);return button;
        }
    }
}
