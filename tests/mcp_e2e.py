import sys,json,os,pathlib,time,subprocess,select,base64
import tempfile
p=pathlib.Path(__file__).resolve().parent.parent
godot=pathlib.Path(sys.argv[1]).resolve()
out=godot.parent
scratch=tempfile.TemporaryDirectory(prefix='forja-mcp-')
d=pathlib.Path(scratch.name)
env=dict(os.environ,FORJA_TEST='1',XDG_DATA_HOME=str(d/'xdg'),XDG_CACHE_HOME=str(d/'cache'),XDG_CONFIG_HOME=str(d/'config'))
profile=d/'xdg'/'ForjaBeta3MCP'
subprocess.run([str(godot),'--headless','--path',str(p/'editor'),'--import'],env=env,check=True,stdout=subprocess.DEVNULL)
log=(d/'godot-e2e.log').open('wb')
editor=subprocess.Popen([str(godot),'--headless','--path',str(p/'editor'),'-s',str(p/'tests/mcp_integration.gd')],stdout=log,stderr=subprocess.STDOUT,env=env)
try:
 for i in range(150):
  if (profile/'ready').exists():break
  assert editor.poll() is None
  time.sleep(.1)
 else: raise RuntimeError('Godot not ready')
 cfg=json.loads((profile/'mcp_forja.json').read_text())['mcpServers']['forja']
 assert pathlib.Path(cfg['command'])==out/'ForjaMCP' and pathlib.Path(cfg['args'][1])==profile/'puente', cfg
 def negotiate(version, expected):
  with subprocess.Popen([cfg['command'],*cfg['args']],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True) as client:
   msg=dict(jsonrpc='2.0',id=1,method='initialize',params=dict(protocolVersion=version,capabilities={},clientInfo=dict(name='forja-test',version='1')))
   stdout,_=client.communicate(json.dumps(msg)+'\n',timeout=10)
   assert json.loads(stdout)['result']['protocolVersion']==expected
 for v,expected in [('2024-11-05','2024-11-05'),('2025-06-18','2025-06-18'),('2099-01-01','2025-06-18')]:
  negotiate(v,expected)
 print('PASS stdio negotiation: 2 supported + unknown fallback')
 mcp=subprocess.Popen([cfg['command'],*cfg['args']],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
 try:
  ident=0
  def req(method,params=None):
   global ident
   ident+=1
   mcp.stdin.write(json.dumps(dict(jsonrpc='2.0',id=ident,method=method,params=params or {}))+'\n')
   mcp.stdin.flush()
   assert select.select([mcp.stdout],[],[],45)[0],method
   obj=json.loads(mcp.stdout.readline()); assert obj['id']==ident,obj
   return obj['result']
  init=req('initialize',{'protocolVersion':'2025-06-18','capabilities':{},'clientInfo':{'name':'forja-test','version':'1'}})
  mcp.stdin.write(json.dumps(dict(jsonrpc='2.0',method='notifications/initialized'))+'\n'); mcp.stdin.flush()
  assert init['serverInfo']['version']=='0.9.8-beta.3-mcp',init
  names={x['name'] for x in req('tools/list')['tools']}
  cases=[('get_rig_info',{},None),('set_rotation_mode',{'bone':1,'rotation_mode':2},None),('set_keyframes',{'keys':[{'bone':1,'frame':2,'dX':1,'solo':1}]},None),('render_frame',{'frame':1},b'\x89PNG'),('apply_palette_and_clean',{'frame':1},b'\x89PNG'),('render_preview_gif',{},b'GIF'),('export_godot_pack',{'action':'MCP_Beta3_fixture'},None)]
  assert names=={x[0] for x in cases}
  bad=req('tools/call',{'name':'apply_palette_and_clean','arguments':{'frame':0}})
  assert bad['isError'] and 'fuera' in bad['content'][0]['text'],bad
  print('PASS rejection over stdio')
  for name,args,magic in cases:
   r=req('tools/call',{'name':name,'arguments':args})
   assert not r['isError'], (name,r['content'][0].get('text'))
   c=r['content'][0]
   if magic: assert base64.b64decode(c['data']).startswith(magic),name
   if name=='export_godot_pack':
    result=json.loads(c['text']); folder=pathlib.Path(result['folder'])
    assert folder.is_relative_to(profile/'Exportaciones') and any(x.endswith('.tscn') for x in result['files']),result
   print('PASS',name)
 finally:
  mcp.terminate();mcp.wait(timeout=5)
finally:
 editor.terminate();editor.wait(timeout=5);log.close()
 print((d/'godot-e2e.log').read_text(),end='')

