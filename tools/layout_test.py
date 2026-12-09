# Layout test: emulates phones (incl. large text), tablets and desktops, walks every screen,
# screenshots it, and flags text spilling out of containers or overlapping.
# Usage: python3 tools/layout_test.py /abs/path/index.html /abs/out/dir [device,device]
import sys, json, asyncio
from playwright.async_api import async_playwright
URL = 'file://' + sys.argv[1]
OUT = sys.argv[2]
only = sys.argv[3].split(',') if len(sys.argv) > 3 else None
CHECK = r"""
(root)=>{
  const bad=[];const sel=e=>{let s=e.tagName.toLowerCase();if(e.id)s+='#'+e.id;else if(e.className&&typeof e.className==='string')s+='.'+e.className.trim().split(/\s+/).join('.');return s};
  const path=e=>{const p=[];while(e&&e!==document.body&&p.length<4){p.unshift(sel(e));e=e.parentElement}return p.join('>')};
  const vis=e=>{const r=e.getBoundingClientRect();const cs=getComputedStyle(e);return r.width>0&&r.height>0&&cs.visibility!=='hidden'&&cs.display!=='none'};
  const clips=e=>{const cs=getComputedStyle(e);return /(auto|scroll|hidden|clip)/.test(cs.overflowX+cs.overflowY)};
  const all=[...root.querySelectorAll('*')].filter(e=>!(e.closest('svg')&&e.tagName.toLowerCase()!=='svg')&&vis(e));
  for(const e of all){
    const cs=getComputedStyle(e);if(cs.position==='absolute'||cs.position==='fixed')continue;
    if(e.closest('.board')&&!e.classList.contains('board'))continue;
    // text spilling out of its own box
    if(!clips(e)&&e.children.length===0&&e.textContent.trim()&&!/^H[12]$/.test(e.tagName)){
      const rg=document.createRange();rg.selectNodeContents(e);const tr=rg.getBoundingClientRect(),r=e.getBoundingClientRect();
      if(tr.right>r.right+1.5||tr.bottom>r.bottom+1.5||tr.left<r.left-1.5)bad.push({kind:'text-spill',el:path(e),text:e.textContent.trim().slice(0,40)});
    }
    if(!clips(e)&&e.scrollWidth>e.clientWidth+1&&e.tagName!=='svg'&&cs.display!=='inline')bad.push({kind:'h-overflow',el:path(e),sw:e.scrollWidth,cw:e.clientWidth});
    // escaping parent
    const p=e.parentElement;if(p&&p!==root.parentElement){const pr=p.getBoundingClientRect(),r=e.getBoundingClientRect();
      const pcs=getComputedStyle(p);
      if(!clips(p)&&pcs.display!=='inline'&&(r.right>pr.right+1.5||r.bottom>pr.bottom+1.5||r.left<pr.left-1.5)&&!e.classList.contains('drift')&&!(p.classList&&p.classList.contains('pack3')))bad.push({kind:'escapes-parent',el:path(e),by:[Math.round(r.right-pr.right),Math.round(r.bottom-pr.bottom)]});}
  }
  // sibling overlap
  for(const p of [root,...all]){const kids=[...p.children].filter(k=>vis(k)&&getComputedStyle(k).display!=='inline'&&!['absolute','fixed'].includes(getComputedStyle(k).position)&&!(k.closest('svg')&&k.tagName.toLowerCase()!=='svg'));
    if(p.closest&&(p.closest('.board')||p.closest('.pack3')))continue;
    for(let i=0;i<kids.length;i++)for(let j=i+1;j<kids.length;j++){const a=kids[i].getBoundingClientRect(),b=kids[j].getBoundingClientRect();
      const ox=Math.min(a.right,b.right)-Math.max(a.left,b.left),oy=Math.min(a.bottom,b.bottom)-Math.max(a.top,b.top);
      if(ox>2&&oy>2)bad.push({kind:'overlap',a:path(kids[i]),b:path(kids[j]),ox:Math.round(ox),oy:Math.round(oy)})}}
  // page-level horizontal scroll
  if(document.documentElement.scrollWidth>window.innerWidth+1)bad.push({kind:'page-h-scroll',sw:document.documentElement.scrollWidth,w:window.innerWidth});
  return bad;
}
"""
DEVICES = [
 # name, w, h, mobile, dpr, fontScale
 ('phone360', 360, 740, True, 3, 1.0),
 ('phone360-bigtext', 360, 740, True, 3, 1.3),
 ('phone412-hugetext', 412, 915, True, 2.6, 1.6),
 ('iphone390', 390, 844, True, 3, 1.0),
 ('small320', 320, 568, True, 2, 1.0),
 ('phone-landscape', 844, 390, True, 3, 1.0),
 ('tablet768', 768, 1024, True, 2, 1.0),
 ('tablet1024', 1024, 768, True, 2, 1.0),
 ('laptop1366', 1366, 768, False, 1, 1.0),
 ('desktop1920', 1920, 1080, False, 1, 1.0),
]
async def shot(page, dev, name, results, rootsel):
    await page.wait_for_timeout(450)
    await page.screenshot(path=f'{OUT}/{dev}-{name}.png')
    root = await page.query_selector(rootsel)
    bad = await page.evaluate(CHECK, root) if root else [{'kind':'missing-root','el':rootsel}]
    results.append({'device':dev,'screen':name,'issues':bad})
async def main():
    results=[]
    async with async_playwright() as p:
        for (dev,w,h,mob,dpr,fs) in DEVICES:
            if only and dev not in only: continue
            args=['--no-sandbox']
            if fs!=1.0: args.append(f'--blink-settings=accessibilityFontScaleFactor={fs},textAutosizingEnabled=true')
            br=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=args)
            url=URL
            if fs!=1.0:
                import re
                src=open(URL[7:]).read()
                def sc(m): return m.group(1)+str(round(float(m.group(2))*fs,1))+'px'
                src=re.sub(r'(font-size:\s*)(\d+(?:\.\d+)?)px',sc,src)
                src=re.sub(r'(font:\s*(?:[0-9]{3}\s+)?)(\d+(?:\.\d+)?)px',sc,src)
                src=re.sub(r'(clamp\()(\d+)px',sc,src)
                path=URL[7:].replace('.html',f'-fs{fs}.html');open(path,'w').write(src);url='file://'+path
            for theme in ['dark'] if 'bigtext' in dev or 'huge' in dev else ['light']:
                ctx=await br.new_context(viewport={'width':w,'height':h},device_scale_factor=dpr,is_mobile=mob,has_touch=mob,color_scheme=theme)
                page=await ctx.new_page()
                errs=[];page.on('pageerror',lambda e:errs.append(str(e)))
                await page.goto(url);await page.wait_for_timeout(600)
                await shot(page,dev,'1-splash',results,'#startOv .sheet')
                await page.click('#play');await page.wait_for_timeout(400)
                await shot(page,dev,'2-howto',results,'#howOv .sheet')
                await page.click('#closeHow')
                await shot(page,dev,'3-game',results,'.app')
                await page.click('#menuBtn');await page.wait_for_timeout(300)
                await shot(page,dev,'4-drawer',results,'#drawerOv .drawer')
                await page.click('#dPuzzles')
                await shot(page,dev,'5-puzzles',results,'#menuOv .sheet')
                await page.click('#goStats')
                await shot(page,dev,'6-progress',results,'#statsOv .sheet')
                await page.click('#statsClose')
                for k in range(4): await page.click('#hint'); await page.wait_for_timeout(80)
                await shot(page,dev,'7-game-hints',results,'.app')
                for k in range(80):
                    if 'Solved' in (await page.text_content('#msg') or '') or await page.is_visible('#winOv.on'): break
                    await page.click('#hint'); await page.wait_for_timeout(40)
                await page.wait_for_timeout(1600)
                await shot(page,dev,'8-win',results,'#winOv .sheet')
                await page.click('#next'); await page.wait_for_timeout(300)
                # lose: double-tap random cells until out of hearts
                for k in range(60):
                    if await page.is_visible('#lostOv.on') or 'Out of hearts' in (await page.text_content('#msg') or ''): break
                    n=await page.locator('.cell').count()
                    loc=page.locator('.cell').nth((k*7+3)%n)
                    await loc.click(timeout=3000); await loc.click(timeout=3000); await page.wait_for_timeout(60)
                await page.wait_for_timeout(700)
                await shot(page,dev,'9-lost',results,'#lostOv .sheet')
                if errs: results.append({'device':dev,'screen':'js-errors','issues':errs})
                await ctx.close()
            await br.close()
    json.dump(results,open(f'{OUT}/report.json','w'),indent=1)
    tot=0
    for r in results:
        if r['issues']:
            tot+=len(r['issues']);print(r['device'],r['screen'],len(r['issues']));[print('   ',json.dumps(i)) for i in r['issues'][:6]]
    print('TOTAL ISSUES',tot,'screens',len(results))
asyncio.run(main())
