import AppKit
import CoreText
import ImageIO

struct Row: Decodable { let kind: String; let text: String; let ends: [Int] }
struct Session: Decodable { let name: String; let rows: [Row] }
let url = Bundle.main.url(forResource: "streams", withExtension: "json") ?? URL(fileURLWithPath:"streams.json")
let sessions = try JSONDecoder().decode([Session].self, from: Data(contentsOf:url))
let models = ["Qwen Coder", "Claude", "DeepSeek", "Codex", "Gemini", "Mistral", "Kimi", "Llama", "Grok", "GLM", "Devstral", "Qwen"]
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func ink(_ hex:Int, _ a:CGFloat=1)->CGColor {
    CGColor(colorSpace:rgb,components:[CGFloat(hex>>16)/255,CGFloat((hex>>8)&255)/255,CGFloat(hex&255)/255,a])!
}
let palette = [0x78E5BF,0xFF9C77,0x82B2FF,0xD4A3FF,0xF5CD73,0x71DBEE,0xF597B7,0x9DE292,0x8AB6FF,0xB9A2FE,0xFFAA75,0x72DEBB]
let icons = [
[0x024,0x042,0x0ff,0x1bd,0x3ff,0x2a5,0x081],
[0x084,0x1ce,0x1fe,0x14a,0x1fe,0x0fc,0x084],
[0x030,0x0fc,0x1fe,0x333,0x3ff,0x0fc,0x1ce],
[0x000,0x1fe,0x3ff,0x273,0x3ff,0x1fe,0x0cc],
[0x102,0x186,0x1fe,0x3ff,0x2cd,0x0fc,0x048],
[0x0cc,0x1fe,0x3ff,0x36b,0x3ff,0x084,0x186],
[0x078,0x0fc,0x1fe,0x1b6,0x1fe,0x0cc,0x132],
[0x186,0x0cc,0x1fe,0x333,0x1fe,0x0fc,0x084],
[0x030,0x0fc,0x1fe,0x3b7,0x3ff,0x1ce,0x102],
[0x000,0x0fc,0x1fe,0x2cd,0x3ff,0x0cc,0x186],
[0x0cc,0x078,0x0fc,0x1fe,0x36b,0x1fe,0x0cc],
[0x048,0x0fc,0x1fe,0x2cd,0x3ff,0x132,0x084]]
let paper=ink(0x0C1017), border=ink(0x28303E), base=ink(0x07090E), white=ink(0xEBF1FA)
let textColor=ink(0xC0CAD9), comment=ink(0x8999AF), purple=ink(0xBE9BF7), blue=ink(0x7DB9FF), gold=ink(0xEDBC7B), mint=ink(0x8BDBB9), code=ink(0xD2DAE7)
let syntax = try! NSRegularExpression(pattern: #""[^"]*"|'[^']*'|\b[0-9]+(?:\.[0-9]+)?\b|\b[A-Za-z_]\w*\b|[+*=<>!/-]+"#)
let keywords = Set("let var def in if else while select where for with by from and insert into as on conflict do nothing returning order limit create unique index return private import fn func yield use pub class fun public try new await async const int float void auto vec3 join fetch values true false none option some assert mut".split(separator:" ").map(String.init))
struct Bit {let start:Int;let stop:Int;let tint:CGColor}
struct Line {
    let kind:String, body:String
    let ends:[Int]
    let tints:[Bit]
    let project:String, prompt:String
    var first:Int
    init(_ kind:String,_ body:String,_ ends:[Int],_ project:String,_ prompt:String,_ first:Int) {
        self.kind=kind; self.body=body; self.ends=ends; self.project=project; self.prompt=prompt; self.first=first
        var spans=[Bit]()
        if kind=="|" {
            let str=body as NSString
            for m in syntax.matches(in:body,range:NSRange(location:0,length:str.length)){
                let s=str.substring(with:m.range), end=NSMaxRange(m.range)
                let c:CGColor
                if s.hasPrefix("\"") || s.hasPrefix("'") { c=mint }
                else if keywords.contains(s.lowercased()) { c=purple }
                else if s.first!.isNumber { c=gold }
                else if end<str.length && str.character(at:end)==40 {c=blue}
                else if s.first!.isUppercase {c=ink(0x7BD6DD)}
                else if !s.first!.isLetter && !s.hasPrefix("_") {c=ink(0xE994A9)}
                else {continue}
                spans.append(Bit(start:m.range.location,stop:end,tint:c))
            }
        }
        tints=spans
    }
}
final class Layout {
    let size:CGSize, unit:CGFloat, font:CTFont, heavy:CTFont, small:CTFont, title:CTFont, dx:CGFloat
    var frames=[CGRect](), lines=[Line](), offsets=[Int](), total=0
    var cache=[Int:CTLine]()
    init(_ size:CGSize) {
        self.size=size
        let u=max(0.4,min(size.width/1470,size.height/830))
        unit=u
        let f=CTFontCreateWithName("Menlo-Regular" as CFString, 11.6*u,nil)
        font=f
        heavy=CTFontCreateWithName("Menlo-Bold" as CFString,11.6*u,nil)
        small=CTFontCreateWithName("Menlo" as CFString,10.5*u,nil)
        title=CTFontCreateWithName("Menlo-Bold" as CFString,12.3*u,nil)
        var glyph=CGGlyph(), ch=UniChar(77), advance=CGSize.zero
        CTFontGetGlyphsForCharacters(f,&ch,&glyph,1)
        CTFontGetAdvancesForGlyphs(f,.horizontal,&glyph,&advance,1)
        dx=advance.width
        let gap=round(8*u), pad=round(11*u)
        let w=(size.width-2*pad-3*gap)/4,h=(size.height-2*pad-2*gap)/3
        for i in 0..<12 {
            frames.append(CGRect(x:round(pad+CGFloat(i%4)*(w+gap)),y:round(pad+CGFloat(i/4)*(h+gap)),width:floor(w),height:floor(h)))
        }
        let cols=max(10,Int((w-35*u)/advance.width)-1)
        for task in sessions {
            offsets.append(total + [65, 171, 251, 138, 72, 203, 165, 52, 126, 201, 49, 146][offsets.count])
            var prompt=""
            for row in task.rows {
                if row.kind==">" {prompt=row.text}
                var begin=0
                while begin<row.ends.count {
                    let start=begin==0 ? 0 : row.ends[begin-1]
                    var end=begin+1
                    while end<row.ends.count && row.ends[end]-start<=cols {end+=1}
                    let ns=row.text as NSString
                    if end<row.ends.count, row.kind != "|" {
                        var k=end
                        while k>begin+1 && row.ends[k-1]-start>cols*2/3 {
                            if ns.character(at:row.ends[k-1])==32 {end=k;break}
                            k-=1
                        }
                    }
                    let cut=begin==0 ? start : min(row.ends[end-1]-1,start+(ns.character(at:start)==32 ? 1:0))
                    let part=ns.substring(with:NSRange(location:cut,length:row.ends[end-1]-cut))
                    let ends=row.ends[begin..<end].map{$0-cut}
                    lines.append(Line(row.kind,part,ends,task.name,prompt,total))
                    total+=ends.count
                    begin=end
                }
            }
        }


    }
    func current(_ tick:Int,_ id:Int)->(Int,Int) {
        let t=(tick+offsets[id])%total
        var lo=0, hi=lines.count
        while lo+1<hi {let m=(lo+hi)/2; if lines[m].first<=t {lo=m} else {hi=m}}
        return (lo,t-lines[lo].first)
    }
    func paint(_ g:CGContext,_ playback:Playback,_ dirty:CGRect) {
        func box(_ r:CGRect,_ colour:CGColor,_ radius:CGFloat=0){
            g.setFillColor(colour)
            if radius>0 { g.addPath(CGPath(roundedRect:r,cornerWidth:radius,cornerHeight:radius,transform:nil));g.fillPath() }
            else {g.fill(r)}
        }
        func string(_ s:String,_ f:CTFont,_ c:CGColor,_ bits:[Bit]=[])->CTLine {
            let a=NSMutableAttributedString(string:s,attributes:[.font:f,.foregroundColor:c])
            for b in bits where b.start<a.length {
                a.addAttribute(.foregroundColor,value:b.tint,range:NSRange(location:b.start,length:min(b.stop,a.length)-b.start))
            }
            return CTLineCreateWithAttributedString(a)
        }
        func draw(_ line:CTLine,_ x:CGFloat,_ y:CGFloat){
            g.textMatrix=CGAffineTransform(scaleX:1,y:-1)
            g.textPosition=CGPoint(x:x,y:y)
            CTLineDraw(line,g)
        }
        let u=unit
        box(dirty,base)
        for (i,r) in frames.enumerated() where r.intersects(dirty) {
            g.saveGState()
            g.translateBy(x:r.minX,y:r.minY)
            let w=r.width,h=r.height, rect=CGRect(origin:.zero,size:r.size)
            let color=palette[i], accent=ink(color)
            let tick=playback.ticks[i], speed=playback.rates[i]
            let (idx,token)=current(tick,i), active=lines[idx]
            let header=round(35*u), step=round(16*u*2)/2, last=h-13*u
            let count=max(1,Int((last-header-36*u)/step)+1)
            let x=14*u, start=28*u
            box(rect,border,10*u)
            box(rect.insetBy(dx:0.8*u,dy:0.8*u),paper,9.3*u)
            let local=dirty.offsetBy(dx:-r.minX,dy:-r.minY)
            if local.minY<header+28*u {
                box(CGRect(x:1*u,y:1*u,width:w-2*u,height:header-1*u),ink(color,0.043),9*u)
                box(CGRect(x:0.8*u,y:header,width:w-1.6*u,height:0.7*u),border)
                let p=round(u*3.5)/2
                for (j,mask) in icons[i].enumerated() {
                    for k in 0..<10 where (mask & (1<<k)) != 0 {
                        box(CGRect(x:x+CGFloat(k)*p,y:round((header-7*p)/2)+CGFloat(j)*p,width:p,height:p),accent)
                    }
                }
                let name=string(models[i],title,white)
                draw(name,40*u,22*u)
                let end=40*u+CGFloat(CTLineGetTypographicBounds(name,nil,nil,nil))
                let repo=string("/ "+active.project,small,comment)
                if end+CGFloat(CTLineGetTypographicBounds(repo,nil,nil,nil))+10*u<w-103*u {
                    draw(repo,end+9*u,21.5*u)
                }
                let rate=string("\(speed) tok/s",small,ink(0xA6B4C7))
                draw(rate,w-x-CGFloat(CTLineGetTypographicBounds(rate,nil,nil,nil)),21.5*u)
                for k in 0..<6 {
                    let val=sin(Double(playback.pulse+k*2+i*29)*0.67)+cos(Double(playback.pulse-k+i*7)*0.98)
                    let bar=round((8+val*2.7)*u)
                    box(CGRect(x:w-(96-CGFloat(k)*4)*u,y:round((header-bar)/2),width:2.2*u,height:bar),ink(color,0.88),0.8*u)
                }
                draw(string("❯",heavy,accent),x,header+19*u)
                let limit=max(4,Int((w-start-x)/dx))
                var prompt=active.prompt
                if prompt.count>limit {prompt=String(prompt.prefix(limit-1))+"…"}
                draw(string(prompt,heavy,white),start,header+19*u)
            }
            var j=idx
            for slot in 0..<count {
                let y=last-CGFloat(slot)*step
                let l=lines[j]
                if y+4*u>=local.minY && y-13*u<=local.maxY {
                    let now=slot==0, n=now ? l.ends[token] : l.body.utf8.count
                    let s=(l.body as NSString).substring(to:n)
                    var c=textColor, mark="", xx=x
                    switch l.kind {
                    case "|": c=code;xx=start;box(CGRect(x:x+2*u,y:y-12*u,width:1.6*u,height:step),ink(color,0.36))
                    case "$": mark="$"; c=ink(0xB8CFF5)
                    case "+": mark="✓"; c=mint
                    case "~": mark="↳"; c=comment
                    case ">": mark="❯"; c=accent
                    default: break
                    }
                    if !mark.isEmpty {xx=start;draw(string(mark,heavy,l.kind=="+" ? mint:accent),x,y)}
                    let key=j*12+i
                    let result:CTLine
                    if !now, let a=cache[key] {result=a}
                    else {
                        result=string(s,font,c,l.tints)
                        if !now && (l.kind != ">" || l.body != active.prompt) {cache[key]=result}
                    }
                    if slot==count-1 {g.setAlpha(0.52)}
                    if l.kind==">" && l.body==active.prompt {
                        draw(string("Working on "+l.project+"…",font,comment),xx,y)
                    } else {draw(result,xx,y)}
                    g.setAlpha(1)
                    if now {
                        let length=l.kind==">" ? 12+l.project.count : n
                        box(CGRect(x:xx+CGFloat(length)*dx+1.5*u,y:y-10*u,width:dx*0.86,height:12*u),accent,0.6*u)
                    }
                }
                j=(j+lines.count-1)%lines.count
            }
            g.restoreGState()
        }
    }
}

if CommandLine.arguments.contains("--preview") {
    let args=CommandLine.arguments
    let size=CGSize(width:Int(args[2])!,height:Int(args[3])!)
    let sc=2
    let layout=Layout(size)
    let g=CGContext(data:nil,width:Int(size.width)*sc,height:Int(size.height)*sc,bitsPerComponent:8,bytesPerRow:0,space:rgb,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    g.translateBy(x:0,y:size.height*CGFloat(sc));g.scaleBy(x:CGFloat(sc),y:-CGFloat(sc))
    var playback=Playback()
    playback.advance(Double(args[4])! / 10)
    layout.paint(g,playback,CGRect(origin:.zero,size:size))
    print(playback.rates, playback.ticks)
    let dst=CGImageDestinationCreateWithURL(URL(fileURLWithPath:args[5]) as CFURL,"public.png" as CFString,1,nil)!
    CGImageDestinationAddImage(dst,g.makeImage()!,nil)
    precondition(CGImageDestinationFinalize(dst))
    print("Grid:",layout.frames.count,"streams,",layout.total,"ticks per loop")
    exit(0)
}

// Rasterize only the narrow strips that change. Core Animation retains the
// rest, including the scrollback, until a new line arrives.
final class Band {
    let layer = CALayer()
    let rect: CGRect
    let scale: CGFloat
    init(_ rect:CGRect, _ scale:CGFloat, _ parent:CALayer) {
        self.rect=rect
        self.scale=scale
        layer.contentsScale=scale
        layer.frame=rect
        layer.isOpaque=true
        parent.addSublayer(layer)
    }
    func display(_ grid:Layout,_ playback:Playback) {
        let w=Int(rect.width*scale), h=Int(rect.height*scale)
        guard let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,
              space:rgb,bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else {return}
        ctx.translateBy(x:0,y:CGFloat(h))
        ctx.scaleBy(x:scale,y:-scale)
        ctx.translateBy(x:-rect.minX,y:-rect.minY)
        grid.paint(ctx,playback,rect)
        layer.contents=ctx.makeImage()
    }
}

final class DeskView: NSView {
    override var isFlipped: Bool {true}
    let grid:Layout
    var playback:Playback
    var bands=[(header:Band,history:Band,tail:Band)]()
    init(_ rect:NSRect,_ state:Playback,_ scale:CGFloat) {
        grid=Layout(rect.size)
        playback=state
        super.init(frame:rect)
        wantsLayer=true
        let parent=layer!
        parent.backgroundColor=base
        for r in grid.frames {
            let top=round(61*grid.unit), tail=round(26*grid.unit)
            func band(_ y:CGFloat,_ height:CGFloat)->Band {
                Band(CGRect(x:r.minX,y:r.minY+y,width:r.width,height:height),scale,parent)
            }
            bands.append((band(0,top),band(top,r.height-top-tail),band(r.height-tail,tail)))
        }
        present(state,force:true)
    }
    required init?(coder:NSCoder){fatalError()}
    func present(_ next:Playback,force:Bool=false) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i,b) in bands.enumerated() {
            let old=grid.current(playback.ticks[i],i).0
            let new=grid.current(next.ticks[i],i).0
            if force || grid.lines[old].prompt != grid.lines[new].prompt || playback.pulse != next.pulse {
                b.header.display(grid,next)
            }
            if force || old != new { b.history.display(grid,next) }
            if force || playback.ticks[i] != next.ticks[i] { b.tail.display(grid,next) }
        }
        playback=next
        CATransaction.commit()
    }
}
final class Controller:NSObject, NSApplicationDelegate {
    var windows=[NSWindow]()
    var item:NSStatusItem!
    var clock:Timer?
    var paused=false, sleeping=false
    var playback=Playback()
    var epoch=ProcessInfo.processInfo.systemUptime
    var showAll=false
    func applicationDidFinishLaunching(_ n:Notification) {
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.image=NSImage(systemSymbolName:"square.grid.3x3.fill",accessibilityDescription:"StreamGrid")
        item.button?.toolTip="StreamGrid · Wallpaper"
        menu()
        rebuild()
        NotificationCenter.default.addObserver(self,selector:#selector(rebuild),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        let notifications=NSWorkspace.shared.notificationCenter
        notifications.addObserver(self,selector:#selector(sleepNow),name:NSWorkspace.screensDidSleepNotification,object:nil)
        notifications.addObserver(self,selector:#selector(wakeNow),name:NSWorkspace.screensDidWakeNotification,object:nil)
        restart()
    }

    @objc func rebuild(){
        windows.forEach{$0.orderOut(nil)}
        windows=[]
        for screen in NSScreen.screens.prefix(showAll ? NSScreen.screens.count : 1) {
            let frame=screen.frame
            let w=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false)
            w.title="StreamGrid"
            w.isReleasedWhenClosed=false
            w.setFrame(frame,display:false)
            w.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle]
            w.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))-1)
            w.ignoresMouseEvents=true
            w.hidesOnDeactivate=false
            w.isOpaque=true
            w.hasShadow=false
            w.backgroundColor=NSColor(cgColor:base)!
            let safe=screen.visibleFrame.intersection(frame.insetBy(dx:0,dy:0))
            let rect=NSRect(x:safe.minX-frame.minX,y:safe.minY-frame.minY,width:safe.width,height:safe.height)
            let background=NSView(frame:NSRect(origin:.zero,size:frame.size))
            let view=DeskView(rect,playback,screen.backingScaleFactor)
            background.addSubview(view)
            w.contentView=background
            windows.append(w)
            w.orderFrontRegardless()
        }
        status()
    }
    func status() {
        let mode = playback.fixed == 0 ? "Variable speed" : "\(playback.fixed) tok/s"
        item.button?.toolTip="StreamGrid · \(paused ? "Paused" : mode)"
    }
    func update() {
        let now=ProcessInfo.processInfo.systemUptime
        let elapsed=now-epoch
        epoch=now
        guard windows.contains(where:{$0.occlusionState.contains(.visible)}) else {return}
        playback.advance(min(elapsed,2))
        for w in windows where w.occlusionState.contains(.visible) {
            (w.contentView?.subviews.first as? DeskView)?.present(playback)
        }
    }
    func restart(){
        clock?.invalidate()
        status()
        epoch=ProcessInfo.processInfo.systemUptime
        guard !paused && !sleeping else {return}
        let hz=playback.fixed == 0 ? 10 : playback.fixed
        let timer=Timer(timeInterval:1.0/Double(hz),repeats:true){[weak self] _ in self?.update()}
        timer.tolerance=0.005
        RunLoop.main.add(timer,forMode:.common)
        clock=timer
    }
    func menu(){
        let m=NSMenu()
        func add(_ name:String,_ action:Selector?,_ key:String="")->NSMenuItem {
            let entry=m.addItem(withTitle:name,action:action,keyEquivalent:key)
            entry.target=self
            return entry
        }
        _=add("StreamGrid   ·   12 sessions",nil)
        m.addItem(.separator())
        _=add(paused ? "Resume":"Pause",#selector(toggle),"p")
        _=add("Skip ahead",#selector(skip),"n")
        m.addItem(.separator())
        for s in [0,5,10,15,20] {
            let opt=add(s==0 ? "Variable speed" : "\(s) tok/s per session",#selector(change(_:)))
            opt.tag=s
            opt.state = s==playback.fixed ? .on : .off
        }
        m.addItem(.separator())
        let multi=add("All displays",#selector(multiple))
        multi.state = showAll ? .on : .off
        _=add("Quit StreamGrid",#selector(quit),"q")
        item.menu=m
    }
    @objc func change(_ sender:NSMenuItem){playback.fixed=sender.tag;rebuild();restart();menu()}
    @objc func multiple(){showAll.toggle();rebuild();menu()}
    @objc func toggle(){paused.toggle();restart();menu()}
    @objc func skip(){playback.advance(Double.random(in:10...38));rebuild();restart()}
    @objc func sleepNow(){sleeping=true;restart()}
    @objc func wakeNow(){sleeping=false;rebuild();restart()}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if let m=item.menu {m.popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)}
        return false
    }
    @objc func quit(){NSApp.terminate(nil)}
}
let app=NSApplication.shared
let controller=Controller()
app.setActivationPolicy(.accessory)
app.delegate=controller
app.run()
