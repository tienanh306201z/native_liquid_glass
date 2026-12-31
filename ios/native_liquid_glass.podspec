#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint native_liquid_glass.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'native_liquid_glass'
  s.version          = '0.4.0'
  s.summary          = 'Native iOS Liquid Glass widgets for Flutter.'
  s.description      = <<-DESC
Native iOS 26+ Liquid Glass widgets for Flutter.
                       DESC
  s.homepage         = 'https://github.com/tienanh306201z/native_liquid_glass'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'native_liquid_glass contributors' => 'https://github.com/tienanh306201z/native_liquid_glass' }
  s.source           = { :path => '.' }
  s.source_files = 'native_liquid_glass/Sources/native_liquid_glass/**/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  s.resource_bundles = { 'native_liquid_glass_privacy' => ['native_liquid_glass/Sources/native_liquid_glass/PrivacyInfo.xcprivacy'] }
end
