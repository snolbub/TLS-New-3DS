# Original synthetic RGSS3 title-to-map transition with viewport and tilemap.
# No game data or game-specific scripts.
results=[]
begin
  Graphics.resize_screen(544,416)
  title=Sprite.new
  title.bitmap=Bitmap.new(544,416)
  title.bitmap.fill_rect(0,0,544,416,Color.new(230,60,35))
  8.times { Graphics.update }
  def sample_rgb
    bitmap=Graphics.snap_to_bitmap
    color=bitmap.get_pixel(48,48)
    bitmap.dispose
    [color.red,color.green,color.blue]
  end
  def near_rgb(actual,expected)
    actual.zip(expected).all? { |a,b| (a-b).abs<16 }
  end
  results << "TLS_TRANSITION_TITLE #{near_rgb(sample_rgb,[230,60,35]) ? 'PASS' : 'FAIL'}"
  Graphics.freeze
  title.bitmap.dispose
  title.dispose
  viewport=Viewport.new(0,0,544,416)
  tilemap=Tilemap.new(viewport)
  tiles=Bitmap.new(512,384)
  tiles.fill_rect(0,0,512,384,Color.new(35,200,80))
  tilemap.bitmaps[1]=tiles
  map=Table.new(17,13,4)
  13.times { |y| 17.times { |x| map[x,y,0]=2816 } }
  tilemap.map_data=map
  tilemap.flags=Table.new(8192)
  Graphics.transition(20)
  8.times { tilemap.update; Graphics.update }
  color=sample_rgb
  results << "TLS_TRANSITION_MAP #{near_rgb(color,[35,200,80]) ? 'PASS' : 'FAIL'} #{color.inspect}"
  Graphics.fadeout(10)
  Graphics.fadein(10)
  8.times { tilemap.update; Graphics.update }
  color=sample_rgb
  results << "TLS_TRANSITION_FADE #{Graphics.brightness==255 && near_rgb(color,[35,200,80]) ? 'PASS' : 'FAIL'} #{Graphics.brightness} #{color.inspect}"
  viewport.color=Color.new(0,0,0,128)
  8.times { tilemap.update; Graphics.update }
  color=sample_rgb
  results << "TLS_TRANSITION_VIEWPORT #{near_rgb(color,[17,100,40]) ? 'PASS' : 'FAIL'} #{color.inspect}"
  # Screen fades normally affect map viewports, not an independent UI.
  # Reproduce a dark world with a visible synthetic dialogue panel.
  viewport.color=Color.new(0,0,0,255)
  ui_viewport=Viewport.new(0,0,544,416)
  ui_viewport.z=200
  panel=Sprite.new(ui_viewport)
  panel.bitmap=Bitmap.new(96,96)
  panel.bitmap.fill_rect(0,0,96,96,Color.new(220,180,50))
  8.times { tilemap.update; Graphics.update }
  color=sample_rgb
  results << "TLS_TRANSITION_DARK_UI #{near_rgb(color,[220,180,50]) ? 'PASS' : 'FAIL'} #{color.inspect}"
  panel.bitmap.dispose
  panel.dispose
  ui_viewport.dispose
  viewport.color=Color.new(0,0,0,0)
  fade=Viewport.new(0,0,544,416)
  fade.z=100
  fade.color=Color.new(0,0,0,255)
  window=Window.new(0,0,112,112)
  window.z=200
  window.opacity=0
  window.contents=Bitmap.new(88,88)
  window.contents.fill_rect(0,0,88,88,Color.new(210,50,170))
  8.times { window.update; tilemap.update; Graphics.update }
  color=sample_rgb
  results << "TLS_TRANSITION_DARK_WINDOW #{near_rgb(color,[210,50,170]) ? 'PASS' : 'FAIL'} #{color.inspect}"
  window.contents.dispose
  window.dispose
  fade.dispose
  viewport.color=Color.new(0,0,0,0)
  8.times { tilemap.update; Graphics.update }
  color=sample_rgb
  results << "TLS_TRANSITION_RESTORE #{near_rgb(color,[35,200,80]) ? 'PASS' : 'FAIL'} #{color.inspect}"
rescue Exception=>e
  results << "TLS_TRANSITION ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/map-transition.txt",(results+["TLS_TRANSITION COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
