import pathlib,sys,time,shutil,subprocess,json
p=pathlib.Path(__file__).resolve().parents[1];loader=pathlib.Path(sys.argv[1]).resolve()
fixture=sys.argv[2]if len(sys.argv)>2 else'core'
root=p/'build'/('core-tests-'+str(time.time_ns()));d=root/'mods/probe';d.mkdir(parents=True);(root/'runtime').mkdir()
shutil.copy2(loader/'runtime/bootstrap.lua',root/'runtime/bootstrap.lua');shutil.copy2(p/'tests'/(fixture+'-fixture.lua'),d/'main.lua')
for name,module,export in [('groups','grouping','PartGroups'),('names','names_zh','PartNames'),('mesh','mesh_access','MeshAccess'),('universal-game','universal','true'),('editor-game','editor','')]:
 source=(p/'mod'/(module+'.lua')).read_text(encoding='utf-8').split('[==[',1)[1].rsplit(']==]',1)[0]
 (d/(name+'.lua')).write_text(source+('\nreturn '+export if export else''),encoding='utf-8')
(d/'mod.ini').write_text('[mod]\napi=azlua1\nid=probe\nentry=main.lua\nenabled=true\n',encoding='utf-8')
r=subprocess.run([str(loader/'build/VMFixture.exe'),str(root)],capture_output=True,timeout=10)
status=json.loads((root/'status.json').read_text());assert r.returncode==0 and status['mods'][0]['state']=='running',status
print((root/'state/probe/proof.txt').read_text())
