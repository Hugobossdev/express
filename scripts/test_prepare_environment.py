import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    'prepare_environment', Path(__file__).with_name('prepare-environment.py'))
config = importlib.util.module_from_spec(spec)
spec.loader.exec_module(config)


class EnvironmentTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.env = self.root / '.env'

    def write(self, extra=''):
        self.env.write_text('API_BASE_URL=http://localhost:3000/api/v1\n' + extra)

    def test_optional_firebase_is_disabled_without_identifiers(self):
        self.write()
        config.prepare(self.env, self.root, 'web')
        generated = (self.root / 'web/firebase-config.js').read_text()
        self.assertIn('"firebase": null', generated)
        self.assertNotIn('apiKey', generated)

    def test_web_and_android_share_environment_without_server_secrets(self):
        self.write('\n'.join([
            'FIREBASE_WEB_API_KEY=public-web-key', 'FIREBASE_WEB_APP_ID=web-app',
            'FIREBASE_MESSAGING_SENDER_ID=123', 'FIREBASE_PROJECT_ID=test-project',
            'FIREBASE_STORAGE_BUCKET=test-bucket',
            'FIREBASE_ANDROID_API_KEY=public-android-key',
            'FIREBASE_ANDROID_APP_ID=android-app',
            'FIREBASE_ANDROID_PACKAGE_NAME=com.example.test',
            'FIREBASE_APP_COMPAT_URL=https://cdn.example.test/app.js',
            'FIREBASE_MESSAGING_COMPAT_URL=https://cdn.example.test/messaging.js',
            'DATABASE_URL=private-database', 'JWT_SIGNING_KEY=private-server-key',
        ]))
        config.prepare(self.env, self.root, 'all')
        web = (self.root / 'web/firebase-config.js').read_text()
        android = json.loads((self.root / 'android/app/google-services.json').read_text())
        self.assertIn('"projectId": "test-project"', web)
        self.assertEqual(android['project_info']['project_id'], 'test-project')
        self.assertEqual(android['client'][0]['api_key'][0]['current_key'], 'public-android-key')
        self.assertNotIn('private-', web)
        self.assertNotIn('private-', json.dumps(android))

    def test_missing_api_and_partial_firebase_fail_before_writing(self):
        for text in ['API_BASE_URL=\n',
                     'API_BASE_URL=http://localhost/api/v1\nFIREBASE_WEB_API_KEY=partial\n']:
            with self.subTest(text=text):
                self.env.write_text(text)
                with self.assertRaises(ValueError):
                    config.prepare(self.env, self.root, 'web')
                self.assertFalse((self.root / 'web/firebase-config.js').exists())

    def test_parser_handles_quotes_and_does_not_execute_shell(self):
        self.env.write_text('export API_BASE_URL="http://localhost/api/v1" # note\n'
                            'VALUE=$(do-not-execute)\n')
        values = config.read_env(self.env)
        self.assertEqual(values['API_BASE_URL'], 'http://localhost/api/v1')
        self.assertEqual(values['VALUE'], '$(do-not-execute)')
        self.env.write_text('A=one\nA=two\n')
        with self.assertRaises(ValueError):
            config.read_env(self.env)

    def test_script_urls_require_https(self):
        with self.assertRaises(ValueError):
            config.require_url('javascript:alert(1)', 'FIREBASE_APP_COMPAT_URL', True)

    def test_google_maps_key_requires_complete_valid_map_settings(self):
        self.write('GOOGLE_MAPS_API_KEY=' + 'a' * 39 + '\n')
        with self.assertRaisesRegex(ValueError, 'GOOGLE_MAPS_TILES_BASE_URL'):
            config.prepare(self.env, self.root, 'web')
        self.write('GOOGLE_MAPS_API_KEY=short&key\n')
        with self.assertRaisesRegex(ValueError, 'GOOGLE_MAPS_API_KEY'):
            config.prepare(self.env, self.root, 'web')


if __name__ == '__main__':
    unittest.main()
