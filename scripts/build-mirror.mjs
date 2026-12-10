#!/usr/bin/env node
import {createHash} from 'node:crypto'
import {execFileSync} from 'node:child_process'
import {cpSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync} from 'node:fs'
import {dirname, join, posix, relative, resolve} from 'node:path'
import {fileURLToPath} from 'node:url'

const repoRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const skillSrc = join(repoRoot, 'skills', 'apily')
const outDir = resolve(process.argv[2] || join(repoRoot, 'dist-mirror'))
const version = process.env.APILY_SKILL_VERSION || '1.0.0'

function walk(dir, base = dir) {
  const results = []
  for (const entry of readdirSync(dir).sort()) {
    const full = join(dir, entry)
    const st = statSync(full)
    if (st.isDirectory()) {
      results.push(...walk(full, base))
    } else if (st.isFile()) {
      const rel = relative(base, full).split('\\').join('/')
      results.push({full, rel})
    }
  }
  return results
}

// Validate SKILL.md frontmatter
const skillMd = readFileSync(join(skillSrc, 'SKILL.md'), 'utf8')
const fmMatch = skillMd.match(/^---\r?\n([\s\S]*?)\r?\n---/)
if (!fmMatch || !/^name:\s*apily$/m.test(fmMatch[1]) || !/^description:\s*.+$/m.test(fmMatch[1])) {
  throw Error('skills/apily/SKILL.md must contain valid YAML frontmatter with name: apily and description')
}

rmSync(outDir, {recursive: true, force: true})
mkdirSync(join(outDir, 'skills', 'apily'), {recursive: true})

// Copy raw files & compute manifest
const files = walk(skillSrc)
const manifestFiles = []
for (const {full, rel} of files) {
  const dest = join(outDir, 'skills', 'apily', ...rel.split('/'))
  mkdirSync(dirname(dest), {recursive: true})
  const bytes = readFileSync(full)
  writeFileSync(dest, bytes)
  manifestFiles.push({
    path: posix.normalize(rel),
    bytes: bytes.length,
    sha256: createHash('sha256').update(bytes).digest('hex')
  })
}

writeFileSync(join(outDir, 'skill.md'), skillMd)
cpSync(join(repoRoot, 'install.sh'), join(outDir, 'install.sh'))

const manifest = {
  name: 'apily',
  version,
  updated_at: new Date().toISOString(),
  files: manifestFiles
}
writeFileSync(join(outDir, 'skills', 'apily', 'manifest.json'), JSON.stringify(manifest, null, 2) + '\n')

// Create deterministic zip containing apily/SKILL.md + apily/references/*.md
const zipPath = join(outDir, 'skills', 'apily.zip')
execFileSync('python3', ['-c', `
import zipfile, pathlib, sys
root = pathlib.Path(sys.argv[1])
out_zip = pathlib.Path(sys.argv[2])
with zipfile.ZipFile(out_zip, 'w', compression=zipfile.ZIP_DEFLATED) as zf:
    for p in sorted(root.rglob('*')):
        if p.is_file() and p.name != 'manifest.json':
            arc = pathlib.Path('apily') / p.relative_to(root)
            zi = zipfile.ZipInfo(str(arc), date_time=(2026, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = 0o644 << 16
            zf.writestr(zi, p.read_bytes())
`, join(outDir, 'skills', 'apily'), zipPath])

console.log(`Built mirror in ${outDir} (${manifestFiles.length} skill files + apily.zip + skill.md + install.sh)`)
