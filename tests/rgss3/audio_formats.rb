# Synthetic Vorbis playback and position only; audibility requires capture.
results=[]
begin
  Audio.bgm_play("Audio/BGM/tone.ogg",80,100,0)
  first=Audio.bgm_pos
  90.times { Graphics.update; Input.update }
  now=Audio.bgm_pos
  results << "TLS_OGG_POSITION #{now>first ? 'PASS' : 'FAIL'} #{first}->#{now}"
  Audio.bgs_play("Audio/BGM/tone.ogg",30,100,0)
  Audio.se_play("Audio/BGM/tone.ogg",30,100)
  60.times { Graphics.update; Input.update }
  ambient=Audio.bgs_pos
  results << "TLS_OGG_BGS #{ambient>0 ? 'PASS' : 'FAIL'} #{ambient}"
  Audio.bgm_stop
  Audio.bgs_stop
  Audio.se_stop
rescue Exception=>e
  results << "TLS_OGG ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/audio-formats.txt",(results+["TLS_OGG COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
