# Synthetic asset resolver tests using only a generated tone fixture.
module ThreeDSWin32Extras
  def self.root
    "sdmc:/rmxp3ds/games/Synthetic"
  end
  def self.report(message)
    # Do not let diagnostic messages affect the actual test results.
  end
end
load File.join(ThreeDSWin32Extras.root, "3ds_asset_compat.rb")
results = []
begin
  value = ThreeDSAssetCompat.open_existing("Audio/BGM/TONE", :audio) do |name|
    raise Errno::ENOENT unless File.file?(File.join(ThreeDSWin32Extras.root, name))
    name
  end
  results << "TLS_ASSET_CASE #{value == 'Audio/BGM/tone.wav' ? 'PASS' : 'FAIL'}"
  begin
    Bitmap.new("Graphics/Tilesets/SyntheticMissing")
    results << "TLS_ASSET_MISSING FAIL unexpected asset"
  rescue Errno::ENOENT => e
    ok = e.message.include?("Graphics/Tilesets/SyntheticMissing")
    results << "TLS_ASSET_MISSING #{ok ? 'PASS' : 'FAIL'} #{e.class}"
  end
  value = ThreeDSAssetCompat.open_existing("Audio/BGM/TONE", :audio) { |name| name }
  results << "TLS_ASSET_RETRY #{value == 'Audio/BGM/tone.wav' ? 'PASS' : 'FAIL'}"
rescue Exception => e
  results << "TLS_ASSET ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/asset-resolution.txt",(results+["TLS_ASSET COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
