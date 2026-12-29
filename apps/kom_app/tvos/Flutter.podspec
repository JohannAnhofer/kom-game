# Platzhalter: Die Engine legt flutter-tvos selbst in die App (siehe Podfile).
Pod::Spec.new do |s|
  s.name                   = 'Flutter'
  s.version                = '1.0.0'
  s.summary                = 'Platzhalter für den Pod Flutter auf tvOS.'
  s.homepage               = 'https://flutter.dev'
  s.license                = { :type => 'BSD' }
  s.author                 = 'Cards of Magic'
  s.source                 = { :http => 'https://flutter.dev' }
  # Ganz leer lässt CocoaPods ihn nicht zu.
  s.preserve_paths         = 'Flutter.podspec'
  s.tvos.deployment_target = '13.0'
end
