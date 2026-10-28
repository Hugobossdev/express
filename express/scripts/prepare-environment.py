#!/usr/bin/env python3
"""Generate public platform configuration from Express .env (no shell evaluation)."""
import argparse
import json
import re
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
WEB_KEYS = {
    'apiKey': 'FIREBASE_WEB_API_KEY',
    'appId': 'FIREBASE_WEB_APP_ID',
    'messagingSenderId': 'FIREBASE_MESSAGING_SENDER_ID',
    'projectId': 'FIREBASE_PROJECT_ID',
    'authDomain': 'FIREBASE_AUTH_DOMAIN',
    'storageBucket': 'FIREBASE_STORAGE_BUCKET',
}
WEB_REQUIRED = tuple(WEB_KEYS.values())[:4]
SCRIPT_KEYS = ('FIREBASE_APP_COMPAT_URL', 'FIREBASE_MESSAGING_COMPAT_URL')
ANDROID_REQUIRED = (
    'FIREBASE_ANDROID_API_KEY', 'FIREBASE_ANDROID_APP_ID',
    'FIREBASE_ANDROID_PACKAGE_NAME', 'FIREBASE_MESSAGING_SENDER_ID',
    'FIREBASE_PROJECT_ID',
)


def read_env(path):
    result = {}
    for number, line in enumerate(path.read_text(encoding='utf-8-sig').splitlines(), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        if line.startswith('export '):
            line = line[7:].strip()
        key, separator, value = line.partition('=')
        key, value = key.strip(), value.strip()
        if not separator or not re.fullmatch(r'[A-Z][A-Z0-9_]*', key):
            raise ValueError(f'Ligne .env invalide : {number}')
        if key in result:
            raise ValueError(f'Variable dupliquée : {key}')
        if value.startswith(('"', "'")):
            quote = value[0]
            end = value.find(quote, 1)
            remainder = value[end + 1:].strip() if end >= 0 else ''
            if end < 0 or (remainder and not remainder.startswith('#')):
                raise ValueError(f'Valeur .env invalide : {key}')
            value = value[1:end]
        else:
            value = value.split('#', 1)[0].strip()
        result[key] = value
    return result


def require(values, keys):
    missing = [key for key in keys if not values.get(key)]
    if missing:
        raise ValueError('Variables requises : ' + ', '.join(missing))


def require_url(value, key, https_only=False):
    parsed = urlsplit(value)
    schemes = ('https',) if https_only else ('http', 'https')
    if parsed.scheme not in schemes or not parsed.hostname or parsed.username or parsed.password:
        raise ValueError(f'URL invalide : {key}')
    if key == 'API_BASE_URL' and (parsed.query or parsed.fragment):
        raise ValueError('API_BASE_URL ne doit pas contenir de paramètres ni de fragment')


def web_config(values):
    configured = any(values.get(key) for key in WEB_REQUIRED)
    if not configured:
        return {'firebase': None, 'scripts': []}
    require(values, WEB_REQUIRED + SCRIPT_KEYS)
    for key in SCRIPT_KEYS:
        require_url(values[key], key, https_only=True)
    return {
        'firebase': {field: values[key] for field, key in WEB_KEYS.items() if values.get(key)},
        'scripts': [values[key] for key in SCRIPT_KEYS],
    }


def android_config(values):
    require(values, ANDROID_REQUIRED)
    return {
        'project_info': {
            'project_number': values['FIREBASE_MESSAGING_SENDER_ID'],
            'project_id': values['FIREBASE_PROJECT_ID'],
            'storage_bucket': values.get('FIREBASE_STORAGE_BUCKET', ''),
        },
        'client': [{
            'client_info': {
                'mobilesdk_app_id': values['FIREBASE_ANDROID_APP_ID'],
                'android_client_info': {'package_name': values['FIREBASE_ANDROID_PACKAGE_NAME']},
            },
            'oauth_client': [],
            'api_key': [{'current_key': values['FIREBASE_ANDROID_API_KEY']}],
            'services': {'appinvite_service': {'other_platform_oauth_client': []}},
        }],
        'configuration_version': '1',
    }


def prepare(env_file, root, target):
    values = read_env(env_file)
    if values.get('USE_DEMO_DATA') != 'true':
        require(values, ('API_BASE_URL',))
        require_url(values['API_BASE_URL'], 'API_BASE_URL')
    if values.get('MAPBOX_PUBLIC_TOKEN'):
        if not re.fullmatch(r'pk\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+', values['MAPBOX_PUBLIC_TOKEN']):
            raise ValueError('MAPBOX_PUBLIC_TOKEN doit être un jeton public pk.')
        require(values, ('MAPBOX_STYLE', 'MAPBOX_API_BASE_URL',
                         'MAPBOX_ATTRIBUTION_URL', 'OPENSTREETMAP_ATTRIBUTION_URL'))
        if not re.fullmatch(r'[A-Za-z0-9_-]+/[A-Za-z0-9_-]+', values['MAPBOX_STYLE']):
            raise ValueError('MAPBOX_STYLE invalide')
        for key in ('MAPBOX_API_BASE_URL', 'MAPBOX_ATTRIBUTION_URL',
                    'OPENSTREETMAP_ATTRIBUTION_URL'):
            require_url(values[key], key, https_only=True)
    # Validate everything before writing either platform's configuration.
    web = web_config(values) if target in ('web', 'all') else None
    android = android_config(values) if target in ('android', 'all') else None
    if web is not None:
        destination = root / 'web/firebase-config.js'
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(
            '// Generated from .env by prepare-environment.py. Do not edit.\n'
            + 'self.MIADOUNOU_FIREBASE_CONFIG = ' + json.dumps(web, ensure_ascii=True) + ';\n',
            encoding='utf-8',
        )
    if android is not None:
        destination = root / 'android/app/google-services.json'
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(json.dumps(android, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--env', type=Path, default=ROOT / '.env')
    parser.add_argument('--target', choices=('web', 'android', 'ios', 'all'), default='web')
    args = parser.parse_args()
    try:
        prepare(args.env, ROOT, args.target)
    except (OSError, ValueError) as error:
        parser.exit(1, f'Configuration Express : {error}\n')
    print('Configuration publique Express générée depuis le fichier env.')
