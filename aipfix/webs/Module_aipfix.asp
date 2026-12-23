<!doctype html>
<!-- Copyright (C) 2026 Ricoreo | SPDX-License-Identifier: GPL-3.0-only -->
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>MC3 AiProtection Fix</title>
<link rel="stylesheet" href="/index_style.css">
<link rel="stylesheet" href="/form_style.css">
<script src="/state.js"></script><script src="/general.js"></script><script src="/popup.js"></script><script src="/help.js"></script><script src="/jquery.js"></script>
<style>
#afLayout{width:980px;table-layout:fixed;margin-left:auto;margin-right:auto;border-spacing:0;border:0;padding:0}
#afNav{width:190px;padding:0;vertical-align:top}
#afPanel{padding:0 0 0 12px;vertical-align:top;min-width:0}
#afPanel #tabMenu{display:none!important}
#af,#af *{box-sizing:border-box}
#af p{margin:10px 0 14px}
#af #history{overflow-wrap:anywhere;word-break:break-word}

#af{font:14px/1.6 system-ui,sans-serif;color:#f2f6f8;background:#394850;padding:22px;border-radius:6px;width:100%;max-width:100%;text-align:left;margin:0;overflow-wrap:anywhere}
#af header,#af .line{display:flex;align-items:center;gap:12px;flex-wrap:wrap}
#af h1{font-size:21px;margin:0;flex:1}#af h2{font-size:15px;background:#26343d;padding:8px 12px;margin:20px 0 0}
#af p,#af small{color:#c8d7dd;font-size:13px}#af a{color:#95e4ed}#af button{font:inherit;color:white;background:#28363e;border:1px solid #72818b;border-radius:5px;padding:5px 13px;cursor:pointer}
#af button:disabled{opacity:.5}#af button:hover{border-color:#74dfee}
#af .line{justify-content:space-between;padding:16px;background:#303e47}
#af #toggle{border-radius:20px;min-width:86px}#af #toggle[aria-checked=true]{background:#087366;border-color:#5ecab8}
#af table{table-layout:fixed;border-collapse:collapse;width:100%;background:#303e47;color:white;font:inherit}
#af td,#af th{padding:10px 14px;border-bottom:1px solid #52616c;text-align:left}#af th{color:#c8d7dd}
#af .ok{color:#70e2bc}#af .warn{color:#ffcc81}#af pre{background:#1e2b33;padding:12px;white-space:pre-wrap;min-height:44px;color:#d0e2ea;font:13px/1.7 monospace;margin:0}
#af footer{margin-top:18px;display:flex;gap:8px;align-items:center;flex-wrap:wrap}
</style></head>
<body onload="init()" onunload="if(window.unload_body)unload_body()">
<div id="TopBanner"></div><div id="Loading" class="popup_bg"></div>
<table id="afLayout" class="content" align="center" cellspacing="0" cellpadding="0"><tr><td id="afNav" valign="top"><div id="mainMenu"></div><div id="subMenu"></div></td>
<td id="afPanel" valign="top"><div id="tabMenu" hidden aria-hidden="true"></div>
<main id="af"><header><img src="/res/icon-aipfix.png" width="46" alt=""><h1>MC3 AiProtection Fix</h1><small>v1.1.1</small><a href="/Module_Softcenter.asp">返回软件中心</a></header>
<p>开启即启用增强修复，覆盖主局域网的 TCP 和 UDP 443。需要 MC3 的 TProxy TCP + UDP 模式，支持 Fake-IP 和 Redir-Host。</p>
<div class="line"><div><strong>自动修复</strong><br><small>每分钟检查一次，重建防火墙后也会检查。</small></div><button role="switch" aria-checked="false" id="toggle" disabled>读取中</button></div>
<h2>本机规则</h2><div class="line"><strong id="state" aria-live="polite">正在读取…</strong><button id="reload">刷新</button></div>
<table><thead><tr><th>目标地址</th><th>TCP 已建立连接</th><th>UDP 443</th></tr></thead>
<tbody><tr><td>IPv4 · Fake-IP</td><td id="r0"></td><td id="r1"></td></tr><tr><td>IPv6 · Fake-IP</td><td id="r2"></td><td id="r3"></td></tr><tr><td>IPv4 · 真实 IP</td><td id="r4"></td><td id="r5"></td></tr><tr><td>IPv6 · 真实 IP</td><td id="r6"></td><td id="r7"></td></tr></tbody></table>
<p id="times"></p><small>真实 IP 使用连接标记最高位。规则就绪仅表示本机规则存在。节点连通性和 AiProtection 防护状态请分别在对应面板确认。</small>
<h2>近期记录</h2><pre id="history">暂无记录</pre>
<footer><button id="fix" disabled>立即检查并修复</button><small>卸载前请先关闭自动修复。关闭不会停止 MC3。</small></footer>
</main></td></tr></table><div id="footer"></div>
<script>
const el=id=>document.getElementById(id);
let active=false;
async function callFix(op){
 const ctrl=new AbortController(),timer=setTimeout(()=>ctrl.abort(),30000);
 el('toggle').disabled=el('fix').disabled=el('reload').disabled=true;
 el('state').textContent='检查中…';
 try{
 const response=await fetch('/_api/',{method:'POST',credentials:'same-origin',signal:ctrl.signal,headers:{'Content-Type':'application/x-www-form-urlencoded; charset=UTF-8','X-Requested-With':'XMLHttpRequest'},body:JSON.stringify({id:Date.now()%99999999,method:'aipfix.sh',params:[op,''],fields:''})});
 const data=(await response.json()).result;
 if(data==='BUSY')throw Error('任务忙或脚本异常，请稍后刷新');
 if(!/^OK/.test(data))throw Error('面板响应异常，请重新登录后刷新');
 const lines=new TextDecoder().decode(Uint8Array.from(atob(data.slice(2)),c=>c.charCodeAt(0))).trim().split('\n');
 if(lines.length<12)throw Error('状态不完整，请刷新');
 active=lines[0]==='1';
 el('toggle').setAttribute('aria-checked',String(active));
 el('toggle').textContent=active?'已开启':'已关闭';
 el('state').textContent=lines[1];el('state').className=lines[1].startsWith('规则齐全')?'ok':'warn';
 el('times').textContent='最近检查  '+lines[2]+'　　最近修复  '+lines[3];
 for(let i=0;i<8;i++){
 const v=lines[i+4],td=el('r'+i);
 td.textContent=v==='11'?'已就绪':v==='na'?'不适用':v==='off'?'未启用':v==='-'?'—':'缺失';
 td.className=v==='11'?'ok':td.textContent==='缺失'?'warn':'';
 }
 el('history').textContent=lines.slice(12).join('\n')||'暂无记录';
 el('toggle').disabled=false;el('fix').disabled=!active;
 }catch(e){el('state').textContent=e.message+' · 请刷新';el('state').className='warn'}
 finally{clearTimeout(timer);el('reload').disabled=false}
}
function init(){
 try{show_menu()}catch(e){}
 el('toggle').onclick=()=>callFix(active?'off':'on');
 el('fix').onclick=()=>callFix('repair');el('reload').onclick=()=>callFix('status');
 callFix('status');
}
</script></body></html>
