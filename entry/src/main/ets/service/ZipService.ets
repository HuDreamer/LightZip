import { zlib } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';

export interface FileInfo {
  name: string;
  size: number;
  isDir: boolean;
}

export interface ExtractResult {
  outDir: string;
  files: FileInfo[];
}

export class ZipService {
  static baseName(path: string): string {
    const clean: string = path.split('?')[0];
    const idx: number = clean.lastIndexOf('/');
    return idx >= 0 ? clean.substring(idx + 1) : clean;
  }

  static formatSize(bytes: number): string {
    if (bytes < 1024) {
      return `${bytes} B`;
    }
    if (bytes < 1024 * 1024) {
      return `${(bytes / 1024).toFixed(1)} KB`;
    }
    return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
  }

  private static copyUriToPath(srcUri: string, destPath: string): void {
    const file = fs.openSync(srcUri, fs.OpenMode.READ_ONLY);
    try {
      fs.copyFileSync(file.fd, destPath);
    } finally {
      fs.closeSync(file);
    }
  }

  static copyPathToUri(srcPath: string, destUri: string): void {
    const file = fs.openSync(destUri, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      fs.copyFileSync(srcPath, file.fd);
    } finally {
      fs.closeSync(file);
    }
  }

  private static listFilesRecursive(dir: string, base: string): FileInfo[] {
    const result: FileInfo[] = [];
    const items: string[] = fs.listFileSync(dir);
    for (const name of items) {
      const fullPath: string = `${dir}/${name}`;
      const relPath: string = base.length > 0 ? `${base}/${name}` : name;
      const st = fs.statSync(fullPath);
      if (st.isDirectory()) {
        result.push({ name: relPath, size: 0, isDir: true });
        const sub: FileInfo[] = ZipService.listFilesRecursive(fullPath, relPath);
        for (const s of sub) {
          result.push(s);
        }
      } else {
        result.push({ name: relPath, size: st.size, isDir: false });
      }
    }
    return result;
  }

  static async extractZip(context: common.Context, zipUri: string): Promise<ExtractResult> {
    const ts: number = Date.now();
    const inZip: string = `${context.cacheDir}/in_${ts}.zip`;
    const outDir: string = `${context.cacheDir}/out_${ts}`;
    ZipService.copyUriToPath(zipUri, inZip);
    try {
      fs.mkdirSync(outDir);
    } catch (e) {
      // outDir may already exist, ignore
    }
    await zlib.decompressFile(inZip, outDir);
    const files: FileInfo[] = ZipService.listFilesRecursive(outDir, '');
    return { outDir: outDir, files: files };
  }

  static getFilePaths(outDir: string, files: FileInfo[]): string[] {
    const paths: string[] = [];
    for (const fi of files) {
      if (!fi.isDir) {
        paths.push(`${outDir}/${fi.name}`);
      }
    }
    return paths;
  }

  static getFileNames(files: FileInfo[]): string[] {
    const names: string[] = [];
    for (const fi of files) {
      if (!fi.isDir) {
        names.push(ZipService.baseName(fi.name));
      }
    }
    return names;
  }

  static async compressUris(context: common.Context, uris: string[], outZipUri: string): Promise<void> {
    const ts: number = Date.now();
    const cacheZip: string = `${context.cacheDir}/out_${ts}.zip`;
    const filePaths: string[] = [];
    try {
      for (let i = 0; i < uris.length; i++) {
        const name: string = ZipService.baseName(uris[i]);
        const safe: string = name.length > 0 ? name : `file_${i}`;
        const dst: string = `${context.cacheDir}/tmp_${ts}_${i}_${safe}`;
        ZipService.copyUriToPath(uris[i], dst);
        filePaths.push(dst);
      }
      const options: zlib.Options = {
        level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION,
        memLevel: zlib.MemLevel.MEM_LEVEL_DEFAULT,
        strategy: zlib.CompressStrategy.COMPRESS_STRATEGY_DEFAULT_STRATEGY
      };
      await zlib.compressFiles(filePaths, cacheZip, options);
      ZipService.copyPathToUri(cacheZip, outZipUri);
    } finally {
      for (const p of filePaths) {
        try {
          fs.unlinkSync(p);
        } catch (e) {
          // ignore
        }
      }
      try {
        fs.unlinkSync(cacheZip);
      } catch (e) {
        // ignore
      }
    }
  }
}