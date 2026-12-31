# Synthetic MP3 test: initial position, playback, ambient and sound effects.
results=[]
begin
  Audio.bgm_play("Audio/BGM/tone.mp3",80,100,0.5)
  start=0
  25.times do
    Graphics.update; Input.update
    start=Audio.bgm_pos
    break if start>0
  end
  75.times { Graphics.update; Input.update }
  now=Audio.bgm_pos
  results << "TLS_MP3_POSITION #{start>=0.45 && now>start ? 'PASS' : 'FAIL'} #{start}->#{now}"
  Audio.bgs_play("Audio/BGM/tone.mp3",30,100,0)
  Audio.se_play("Audio/BGM/tone.mp3",25,100)
  60.times { Graphics.update; Input.update }
  ambient=Audio.bgs_pos
  results << "TLS_MP3_BGS #{ambient>0 ? 'PASS' : 'FAIL'} #{ambient}"
  Audio.bgm_stop
  Audio.bgs_stop
  Audio.se_stop
rescue Exception=>e
  results << "TLS_MP3 ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/audio-mp3.txt",(results+["TLS_MP3 COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
