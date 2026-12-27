## Archive & Zip Upload / Import Safety

Treat every uploaded archive (`.zip`, backup bundle, import package) as hostile input. Port these structural bounds from production backup/restore pipelines (`backup.ts`, `zip.ts`):

1. **Pre-parse size ceiling (`MAX_ARCHIVE_BYTES`):** Enforce a strict archive byte limit (e.g., `64 * 1024 * 1024`) on the incoming buffer/request *before* scanning EOCD/central-directory headers or verifying CRCs.
2. **ZipSlip elimination (in-memory reading or canonical prefix guard):**
   - **Preferred:** Parse the archive in memory into `Map<string, Buffer>` (e.g., reading EOCD + central directory, verifying compression method, local-header offsets, exact compressed/uncompressed bounds, and `crc32`) — no filesystem extraction means ZipSlip path traversal is structurally impossible.
   - **If disk extraction is unavoidable:** Reject absolute paths, drive/UNC prefixes, `..` segments, and symlinks; resolve `path.resolve(destDir, entryName)` and assert `resolved.startsWith(canonicalDestDir + path.sep)` before writing any byte.
3. **`isSaneKdf` bounds before `scrypt`:** If an encrypted archive carries KDF header parameters (`N`, `r`, `p`), validate them **before** calling `scrypt` so a crafted header cannot weaponize CPU or gigabytes of RAM:
   - Require `N` to be a power of two within a bounded window (e.g., `[2^15, 2^18]`), `r` in `[8, 16]`, `p` in `[1, 4]`, and `128 * N * r <= SCRYPT_MAXMEM` (e.g., `256 MB`).
4. **Bounded decompression (`inflate(..., { maxOutputLength })`):** Cap decompressed plaintext size (e.g., `MAX_PAYLOAD_BYTES = 256 MB`) inside `zlib.inflate` / `inflateRaw` *before* `JSON.parse`, stopping zip bombs even inside authenticated/decrypted payloads.
5. **Strict member, payload, and table/key allowlists:**
   - Require exact expected archive entries (e.g., `manifest.json` + `backup.bin`) and reject unexpected formats/versions explicitly.
   - Reject unknown top-level payload keys (`PAYLOAD_KEYS`), unknown table/entity names, and out-of-range settings rather than silently ignoring them.
   - Never trust `tenantId` / `accountId` stored inside an uploaded archive — always overwrite ownership fields from the authenticated caller's scope inside a single rollback-safe database transaction.
