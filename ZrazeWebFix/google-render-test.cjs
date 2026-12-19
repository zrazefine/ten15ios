/* Synthetic rendering test. No live Google requests, user data or accounts. */
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {webkit}=require(process.env.ZW_RENDER_DEPS+'/playwright');
const {PNG}=require(process.env.ZW_RENDER_DEPS+'/pngjs');
const source=fs.readFileSync(__dirname+'/polyfills.js','utf8');
const fixture='<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><style>'+
'html,body{margin:0;background:#18191b;color:#e8eaed;font:16px Arial}#rso{width:100%;display:flow-root}'+
'.MjjYud,.module{background:#1c1d1f;margin:0 0 10px;display:flow-root}.panel{display:block;background:#222429;padding:18px}.square{background:#222429;padding:14px}#questions>.panel,#overview>.panel{margin-bottom:8px}#questions>.panel{background:#202123}#questions .square{background:#202123}#overview [role=listbox]{display:block;padding:4px}#header{height:64px;background:#222429}'+
'h2,h3{margin:0 0 12px}a{color:#a8c7fa}button{background:#303134;color:white;border:1px solid #5f6368;border-radius:20px;padding:12px}'+
'.row{padding:10px;border-top:1px solid #555}.floating{position:absolute;top:22px;right:-5px;background:#303134;padding:10px;z-index:2}'+
'</style><header id="header"></header><main id="main"><div id="rso">'+
'<div id="standard" class="MjjYud"><div class="panel"><div class="g"><h3><a href="/example">Example result</a></h3><p>Search snippet</p></div></div></div>'+
'<section id="questions" class="module"><g-section class="panel" tabindex="-1"><h2>Related questions</h2><div class="square"><button id="question" aria-expanded="false">What is it?</button><div id="answer" hidden>Answer</div><div class="row">Another question</div></div></g-section></section>'+
'<article id="overview" class="module"><g-overview class="panel"><div class="square"><h2>Overview</h2><p>Sample summary with original content.</p><div role="listbox">Inline list</div><button id="expand" aria-expanded="false">Expand</button><div id="more" hidden>More content</div></div></g-overview></article>'+
'<div id="with-menu" class="MjjYud" style="position:relative"><div class="panel"><h3><a href="/example">Result with menu</a></h3><button id="trigger" aria-haspopup="menu" aria-expanded="false">Menu</button><div id="popup" role="menu" class="floating" hidden>Menu content</div></div></div>'+
'</div></main><script>document.getElementById("question").onclick=function(){this.setAttribute("aria-expanded","true");document.getElementById("answer").hidden=false};document.getElementById("expand").onclick=function(){this.setAttribute("aria-expanded","true");document.getElementById("more").hidden=false};document.getElementById("trigger").onclick=function(){var open=this.getAttribute("aria-expanded")!=="true";this.setAttribute("aria-expanded",String(open));document.getElementById("popup").hidden=!open};</script>';
(async()=>{
  const browser=await webkit.launch({headless:true});
  try{
    const page=await browser.newPage({viewport:{width:414,height:1000},deviceScaleFactor:1});
    await page.route('https://www.google.com/**',r=>r.fulfill({contentType:'text/html',body:fixture}));
    await page.goto('https://www.google.com/search?q=fixture');
    await page.evaluate(script=>{window.ZW_CONFIG={enabled:true,blocked:[],disabledGroups:[],disabledProfiles:[],googleLook:true};(0,eval)(script);},source);
    await page.waitForTimeout(250);
    const cards=await page.locator('[data-zw-google-card="1"]').count();
    assert.equal(cards,4);
    assert.equal(await page.locator('[data-zw-google-first="1"]').count(),1);
    const header=await page.locator('#header').boundingBox(), first=await page.locator('#standard').boundingBox();
    assert.equal(first.y-(header.y+header.height),10,'first card spacing');
    const screen=PNG.sync.read(await page.screenshot());
    const pixel=(x,y)=>Array.from(screen.data.subarray((screen.width*y+x)*4,(screen.width*y+x)*4+3));
    for(const id of ['standard','questions','overview']){
      const loc=page.locator('#'+id),r=await loc.boundingBox();
      assert.equal(await loc.evaluate(e=>getComputedStyle(e).overflow),'hidden');
      const expected=id==='questions'?[32,33,35]:[34,36,41];
      assert.equal(await loc.evaluate(e=>getComputedStyle(e).backgroundColor),'rgb('+expected.join(', ')+')',id+' native color');
      // Match the screenshot defect: darker strips beneath shorter inner panels.
      assert.deepEqual(pixel(Math.floor(r.x+r.width/2),Math.floor(r.y+r.height-2)),expected,id+' bottom color');
      assert.deepEqual(pixel(Math.floor(r.x+r.width/2),Math.floor(r.y+2)),expected,id+' top color');
      // Outside the radius, all four corner pixels must be page background.
      for(const [x,y] of [[r.x+1,r.y+1],[r.x+r.width-2,r.y+1],[r.x+1,r.y+r.height-2],[r.x+r.width-2,r.y+r.height-2]]){
        assert.deepEqual(pixel(Math.floor(x),Math.floor(y)),[24,25,27],id+' corner');
      }
    }
    await page.locator('#question').click();await page.locator('#expand').click();await page.waitForTimeout(220);
    assert.equal(await page.locator('#answer').isVisible(),true);
    assert.equal(await page.locator('#more').isVisible(),true);
    assert.equal(await page.locator('#questions').evaluate(e=>getComputedStyle(e).overflow),'hidden');
    assert.equal(await page.locator('#overview').evaluate(e=>getComputedStyle(e).overflow),'hidden');
    await page.locator('#trigger').click();await page.waitForTimeout(200);
    assert.equal(await page.locator('#popup').isVisible(),true);
    assert.equal(await page.locator('#with-menu').evaluate(e=>getComputedStyle(e).overflow),'visible');
    await page.locator('#trigger').click();await page.waitForTimeout(200);
    assert.equal(await page.locator('#with-menu').evaluate(e=>getComputedStyle(e).overflow),'hidden');
    console.log('Google synthetic browser rendering: top spacing, custom elements, uniform corners/edges and popup handling passed.');
  }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
