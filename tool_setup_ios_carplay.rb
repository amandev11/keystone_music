#!/usr/bin/env ruby
# Adds CarPlay (audio) to the Runner target: Swift scene delegate, CarPlay scene in Info.plist and the
# com.apple.developer.carplay-audio entitlement. Needs tool_setup_ios_intents.rb to have run (it uses AuroraSiri).
# Apple must have granted the CarPlay audio entitlement to the signing account, otherwise CarPlay ignores the app. Idempotent.
require 'xcodeproj'
require 'fileutils'

root = File.expand_path(__dir__)
proj_path = File.join(root, 'ios', 'Runner.xcodeproj')
abort 'ios/Runner.xcodeproj not found: run tool_setup.py first' unless File.exist?(proj_path)
abort 'Run tool_setup_ios_intents.rb first (CarPlay reuses its Siri command path).' unless File.exist?(File.join(root, 'ios', 'Runner', 'AuroraIntents.swift'))
project = Xcodeproj::Project.open(proj_path)
runner = project.targets.find { |t| t.name == 'Runner' }
exit 0 if runner.source_build_phase.files_references.any? { |f| f && f.path == 'KeystoneCarPlay.swift' }

FileUtils.cp(File.join(root, 'native', 'ios', 'Runner', 'KeystoneCarPlay.swift'), File.join(root, 'ios', 'Runner', 'KeystoneCarPlay.swift'))
group = project.main_group['Runner'] || project.main_group.new_group('Runner', 'Runner')
runner.add_file_references([group.new_file('KeystoneCarPlay.swift')])
runner.add_system_frameworks(%w[CarPlay])

# CarPlay scene next to the existing phone scene.
plist_path = File.join(root, 'ios', 'Runner', 'Info.plist')
plist = Xcodeproj::Plist.read_from_path(plist_path)
configs = (plist['UIApplicationSceneManifest'] ||= {})['UISceneConfigurations'] ||= {}
configs['CPTemplateApplicationSceneSessionRoleApplication'] = [{
  'UISceneClassName' => 'CPTemplateApplicationScene',
  'UISceneConfigurationName' => 'CarPlay',
  'UISceneDelegateClassName' => '$(PRODUCT_MODULE_NAME).KeystoneCarPlaySceneDelegate',
}]
Xcodeproj::Plist.write_to_path(plist, plist_path)

# Entitlement.
ent_path = File.join(root, 'ios', 'Runner', 'Runner.entitlements')
ents = File.exist?(ent_path) ? Xcodeproj::Plist.read_from_path(ent_path) : {}
ents['com.apple.developer.carplay-audio'] = true
Xcodeproj::Plist.write_to_path(ents, ent_path)
ents_group = project.main_group['Runner'] || group
ents_group.new_file('Runner.entitlements') unless ents_group.files.any? { |f| f.path == 'Runner.entitlements' }
runner.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements' }

project.save
puts 'CarPlay added to Runner.'
