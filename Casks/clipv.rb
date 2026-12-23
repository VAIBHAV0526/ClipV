cask "clipv" do
  version "1.1.0"
  sha256 "7f8ce96d04c1b3dd5e440e2679758f30e38ca51d25951de53d1c4e7390945882"

  url "https://github.com/VAIBHAV0526/ClipV/releases/download/v#{version}/ClipV-#{version}-macos.dmg"
  name "ClipV"
  desc "Windows Win+V style clipboard history and emoji/symbols picker for macOS"
  homepage "https://github.com/VAIBHAV0526/ClipV"

  depends_on macos: ">= :sonoma"

  app "ClipV.app"

  zap trash: [
    "~/Library/Application Support/ClipV",
    "~/Library/Preferences/com.vaibhav.ClipV.plist",
  ]

  caveats <<~EOS
    ClipV is currently ad-hoc signed rather than Apple-notarized.
    If macOS blocks the first launch, run:
      xattr -cr /Applications/ClipV.app

    To enable direct auto-paste (⌘V) and text-caret positioning, grant
    Accessibility access in System Settings → Privacy & Security → Accessibility.
  EOS
end
