// Run from a trusted project root with package-lock.json v2/v3 (Linux, pnpm 12.30.1).
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const lock = JSON.parse(readFileSync('package-lock.json', 'utf8'))
if (![2, 3].includes(lock.lockfileVersion) || !lock.packages) {
  throw new Error('Expected package-lock.json v2 or v3')
}

const cache = execFileSync('npm', ['config', 'get', 'cache'], { encoding: 'utf8' }).trim()
const root = join(cache, '_cacache', 'content-v2', 'sha512')
const temp = mkdtempSync(join(tmpdir(), 'npm-to-pnpm-'))
const seen = new Set()
let found = 0
let skipped = 0

try {
  for (const [name, pkg] of Object.entries(lock.packages)) {
    if (!name) continue
    if (!/^sha512-[A-Za-z0-9+/]{86}==$/.test(pkg.integrity)) {
      skipped++
      continue
    }
    if (seen.has(pkg.integrity)) continue
    seen.add(pkg.integrity)

    const hash = Buffer.from(pkg.integrity.slice(7), 'base64').toString('hex')
    const file = join(root, hash.slice(0, 2), hash.slice(2, 4), hash.slice(4))
    let bytes
    try {
      bytes = readFileSync(file)
    } catch (error) {
      if (error.code === 'ENOENT') continue
      throw error
    }
    if (createHash('sha512').update(bytes).digest('hex') !== hash) {
      throw new Error('Cache integrity mismatch for ' + name)
    }
    writeFileSync(join(temp, hash + '.tgz'), bytes)
    found++
  }

  console.log('Cached: %d, missing: %d, skipped: %d', found, seen.size - found, skipped)
  if (!found) throw new Error('No matching tarballs in ' + root)
  execFileSync('pnpm', ['store', 'add', '--loglevel=error', temp], { stdio: 'inherit' })
  console.log('Imported %d tarballs into the pnpm store.', found)
} finally {
  rmSync(temp, { recursive: true, force: true })
}
