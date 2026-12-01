cask "skey" do
  version "1.0.17"
  sha256 "e77cd41c092e53ede3930b4e457e7e730fd56178b7a0d5e64dd55627561e0718"

  # Release tags are platform prefixed (mac-v1.0.10). The previous "v#{version}" form
  # pointed at tags that have never existed, so every brew install fetched a 404.
  url "https://github.com/Nam088/skey/releases/download/mac-v#{version}/SKey-Installer.dmg"
  name "SKey"
  desc "Modern, high-performance Vietnamese input engine and utilities"
  homepage "https://github.com/Nam088/skey"

  depends_on macos: :sonoma

  app "SKey.app"

  uninstall quit: "com.nam088.skey"

  zap trash: [
    "~/Library/Application Support/com.nam088.skey",
    "~/Library/Caches/com.nam088.skey",
    "~/Library/Preferences/com.nam088.skey.plist",
    "~/Library/Saved Application State/com.nam088.skey.savedState",
  ]
end
