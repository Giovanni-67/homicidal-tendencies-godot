"""Check the reviewed prop inventory without executing downloaded content."""
import hashlib
import json
import struct
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
ALLOWED = {'.glb', '.gltf', '.bin', '.png', '.jpg'}

def image_size(data):
    if data.startswith(b'\x89PNG\r\n\x1a\n'):
        return struct.unpack_from('>II', data, 16)
    assert data[:2] == b'\xff\xd8', 'Unexpected image signature'
    pos = 2
    while pos < len(data):
        assert data[pos] == 255, 'Invalid JPEG segment'
        while data[pos] == 255:
            pos += 1
        marker = data[pos]
        pos += 1
        length = struct.unpack_from('>H', data, pos)[0]
        assert length >= 2
        if marker in {0xc0, 0xc1, 0xc2}:
            height, width = struct.unpack_from('>HH', data, pos + 3)
            return width, height
        pos += length
    raise AssertionError('Missing JPEG dimensions')

def inspect_model(path, max_texture_size=1024, allow_transform_animation=False):
    data = path.read_bytes()
    binary = None
    if path.suffix == '.glb':
        magic, version, size = struct.unpack_from('<4sII', data)
        assert magic == b'glTF' and version == 2 and size == len(data)
        length, kind = struct.unpack_from('<II', data, 12)
        assert kind == 0x4e4f534a
        gltf = json.loads(data[20:20 + length])
        offset = 20 + length
        bin_length, bin_kind = struct.unpack_from('<II', data, offset)
        assert bin_kind == 0x004e4942 and offset + 8 + bin_length == len(data)
        binary = data[offset + 8:]
    else:
        gltf = json.loads(data)
    assert gltf['asset']['version'] == '2.0'
    assert not gltf.get('skins'), 'Unskinned props only'
    assert allow_transform_animation or not gltf.get('animations'), 'Static props only'
    for animation in gltf.get('animations', []):
        for channel in animation['channels']:
            assert channel['target']['path'] in {'translation', 'rotation', 'scale'}
            assert 0 <= channel['target']['node'] < len(gltf['nodes'])
    assert set(gltf.get('extensionsUsed', [])) <= {'KHR_materials_specular', 'KHR_materials_ior'}
    buffers = []
    for item in gltf.get('buffers', []):
        if 'uri' in item:
            uri = PurePosixPath(item['uri'])
            assert not uri.is_absolute() and '..' not in uri.parts and ':' not in str(uri) and '\\' not in str(uri)
            assert uri.suffix in ALLOWED
            buffers.append((path.parent / str(uri)).read_bytes())
        else:
            assert binary is not None
            buffers.append(binary)
        assert len(buffers[-1]) >= item['byteLength']
    for view in gltf.get('bufferViews', []):
        assert 0 <= view.get('byteOffset', 0) <= len(buffers[view['buffer']])
        assert view.get('byteOffset', 0) + view['byteLength'] <= len(buffers[view['buffer']])
    for item in gltf.get('images', []):
        if 'uri' in item:
            uri = PurePosixPath(item['uri'])
            assert not uri.is_absolute() and '..' not in uri.parts and ':' not in str(uri) and '\\' not in str(uri)
            assert uri.suffix in {'.jpg', '.png'}
            image = (path.parent / str(uri)).read_bytes()
        else:
            view = gltf['bufferViews'][item['bufferView']]
            start = view.get('byteOffset', 0)
            image = buffers[view['buffer']][start:start + view['byteLength']]
        width, height = image_size(image)
        assert 0 < width <= max_texture_size and 0 < height <= max_texture_size
    triangles = 0
    for mesh in gltf['meshes']:
        for primitive in mesh['primitives']:
            assert primitive.get('mode', 4) == 4
            triangles += gltf['accessors'][primitive['indices']]['count'] // 3
    assert 0 < triangles < 50_000
    return triangles

def verify():
    manifest = json.loads((ROOT / 'assets/props/source-log.json').read_text(encoding='utf-8'))
    total = 0
    for asset in manifest:
        assert asset['creator'] and asset['source_url'].startswith('https://')
        assert asset['license'] in {'CC0-1.0', 'CC-BY-3.0'}
        for item in asset['files']:
            path = ROOT / item['path']
            assert path.suffix in ALLOWED and not path.is_symlink()
            data = path.read_bytes()
            assert len(data) == item['bytes'] and len(data) < 3_000_000
            assert hashlib.sha256(data).hexdigest() == item['sha256']
            total += len(data)
        assert inspect_model(ROOT / asset['model']) == asset['triangles']
    assert total < 12_000_000
    expected = {item['path'] for asset in manifest for item in asset['files']}
    actual = {p.relative_to(ROOT).as_posix() for p in (ROOT / 'assets/props/reviewed').rglob('*') if p.is_file() and not p.name.endswith(('.import', '.uid'))}
    assert expected == actual, 'Unexpected or missing imported content'
    verify_office_equipment()
    print(f'Reviewed props: {len(manifest)} assets, {total:,} bytes; hashes, references, formats and budgets PASS')

def verify_office_equipment():
    """Pin original authored props separately from third-party asset inventory."""
    provenance = json.loads((ROOT/'art-source/high_detail/metro/provenance-equipment.json').read_text(encoding='utf-8'))
    assert provenance['schema'] == 1
    assert {a['runtime_id'] for a in provenance['assets']} == {'officePrinter', 'officeNotepads'}
    for asset in provenance['assets']:
        assert asset['source_license'].startswith('Original project-authored')
        assert asset['source_script'] == 'tools/build_office_equipment.py'
        assert hashlib.sha256((ROOT/asset['source_script']).read_text(encoding='utf-8').encode('utf-8')).hexdigest() == asset['source_script_sha256']
        for item, limit in [(asset, 4500), (asset['low_reference'], 250)]:
            path = ROOT/item['path']
            assert not path.is_symlink() and path.suffix == '.glb'
            data = path.read_bytes()
            assert len(data) == item['bytes'] and len(data) < 250_000
            assert hashlib.sha256(data).hexdigest() == item['sha256']
            assert inspect_model(path) == item['triangles'] <= limit
            length = struct.unpack_from('<I', data, 12)[0]
            model = json.loads(data[20:20+length])
            assert len(model['meshes']) == 1 and not model.get('images')
            assert not model.get('extensionsUsed') and not model.get('animations') and not model.get('skins')
            assert len(model['meshes'][0]['primitives']) == item['material_surfaces'] <= 6
    print('Original office equipment: pinned, static, self-contained Low + optional High GLBs PASS')


if __name__ == '__main__':
    verify()
