#!/usr/bin/env python3
"""Leid het MCP-toolregister af uit de bestaande protocoloperaties."""
import argparse
import json
from pathlib import Path
import re
import sys

import yaml

ROOT = Path(__file__).resolve().parents[2]
CONTRACT = ROOT / 'docs/pleya-protocol/v1/openapi.yaml'
OUTPUT = ROOT / 'pleya_server/internal/mcp/operations.json'
POLICY = Path(__file__).with_name('mcp_policy.json')

# G1 (contractvoorstel hoofdstuk 2 en 10): klasse D krijgt nooit een tool.
D_OPERATIONS = {'createUser', 'createApiToken'}
CLASSES = {'a', 'a2', 'b', 'c'}
# De besturing van een operation: uitvoeren en annuleren, nooit goedkeuren.
CONTROL_PATHS = {
    'executeOperation': '/management/operations/{operation_id}/execute',
    'cancelOperation': '/management/operations/{operation_id}/cancel',
}
IDEMPOTENCY_KEY = {
    'type': 'string', 'minLength': 16, 'maxLength': 128,
    'description': 'Eigen sleutel per bedoelde handeling; dezelfde sleutel met dezelfde invoer geeft dezelfde operation terug.',
}


def generate(spec, policy=None):
    policy = json.loads(POLICY.read_text()) if policy is None else policy
    def resolve(value):
        while isinstance(value, dict) and '$ref' in value:
            target = spec
            for part in value['$ref'].removeprefix('#/').split('/'):
                target = target[part]
            value = target
        return value

    def schema(value, definitions):
        if isinstance(value, list):
            return [schema(v, definitions) for v in value]
        if not isinstance(value, dict):
            return value
        if '$ref' in value:
            ref = value['$ref']
            assert ref.startswith('#/components/schemas/'), ref
            name = ref.rsplit('/', 1)[1]
            if name not in definitions:
                definitions[name] = {}
                definitions[name] = schema(resolve(value), definitions)
            return {'$ref': '#/$defs/' + name}
        return {k: schema(v, definitions) for k, v in value.items()}

    tools = []
    names = set()
    for path, entry in spec['paths'].items():
        for method, operation in entry.items():
            if method not in {'get', 'post', 'put', 'patch', 'delete', 'head', 'options'}:
                continue
            name = operation['operationId']
            assert re.fullmatch(r'[A-Za-z0-9_-]{1,128}', name) and name not in names, name
            names.add(name)
            assert name in policy, f'ongeclassificeerde operatie: {name}'
            rule = policy[name]
            assert rule.get('method') == method.upper() and rule.get('path') == path, f'classificatie verouderd: {name}'
            access = rule.get('access')
            assert access in {'read', 'blocked', 'prepare', 'control'} and rule.get('reason', '').strip(), f'onvolledige classificatie: {name}'
            if access == 'blocked':
                continue
            classes = rule.get('classes')
            if access == 'prepare':
                assert name not in D_OPERATIONS, f'klasse D krijgt geen voorbereidtool: {name}'
                assert isinstance(classes, list) and classes and set(classes) <= CLASSES and len(set(classes)) == len(classes), f'voorbereidtool zonder geldige klasse: {name}'
                assert method != 'get' and operation.get('security') != [], f'onveilige voorbereidtool: {name}'
            else:
                assert classes is None, f'klassen horen alleen bij prepare: {name}'
            if access == 'control':
                assert CONTROL_PATHS.get(name) == path and method == 'post', f'onbekende besturing: {name}'
            if access == 'read':
                assert method == 'get' and (operation.get('security') != [] or name == 'getInfo'), f'onveilige leestool: {name}'
            definitions = {}
            properties = {}
            required = []
            parameters = [resolve(p) for p in entry.get('parameters', []) + operation.get('parameters', [])]
            for location in ('path', 'query', 'header'):
                selected = [p for p in parameters if p['in'] == location]
                if not selected:
                    continue
                group = {'type': 'object', 'properties': {p['name']: schema(p['schema'], definitions) for p in selected}, 'additionalProperties': False}
                needed = [p['name'] for p in selected if p.get('required')]
                if needed:
                    group['required'] = needed
                    required.append(location)
                properties[location] = group
            if 'requestBody' in operation and access != 'control':
                body = resolve(operation['requestBody'])
                assert set(body['content']) == {'application/json'}, name
                properties['body'] = schema(body['content']['application/json']['schema'], definitions)
                if body.get('required'):
                    required.append('body')
            destructive = False
            description = operation.get('description', operation.get('summary', name))
            if access == 'prepare':
                # Een voorbereidtool voert niets uit: de server maakt een preview
                # en een mens keurt goed in Pleya Web (hoofdstuk 10).
                properties['idempotency_key'] = dict(IDEMPOTENCY_KEY)
                required.append('idempotency_key')
                destructive = bool({'a2', 'c'} & set(classes))
                description = ('Bereidt een operation voor (klasse ' + ', '.join(classes) + '); voert niets uit. '
                               'De server maakt de preview; na het akkoord in Pleya Web voert executeOperation precies één keer uit. '
                               + description)
            inputs = {'type': 'object', 'properties': properties, 'additionalProperties': False}
            if required:
                inputs['required'] = required
            if definitions:
                inputs['$defs'] = definitions
            tool = {'name': name, 'method': method.upper(), 'path': path, 'kind': access, 'destructive': destructive, 'description': description, 'inputSchema': inputs}
            if access == 'prepare':
                tool['classes'] = classes
            tools.append(tool)
    assert names == set(policy), 'classificatie bevat verwijderde operaties'
    return sorted(tools, key=lambda t: t['name'])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    tools = generate(yaml.safe_load(CONTRACT.read_text()))
    result = json.dumps(tools, ensure_ascii=False, indent=2) + '\n'
    if args.check:
        if not OUTPUT.exists() or OUTPUT.read_text() != result:
            print('MCP-register wijkt af van OpenAPI', file=sys.stderr)
            return 1
    else:
        OUTPUT.write_text(result)
    print(f'MCP-register: {len(tools)} operaties gecontroleerd' if args.check else f'MCP-register: {len(tools)} operaties gegenereerd')
    return 0


if __name__ == '__main__':
    sys.exit(main())
