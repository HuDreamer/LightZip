import { zlib } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';

export interface ExtractResult {
  outDir: string;
  files: string[];
}

export class ZipService {
  private static baseName(path: string): string {
    const clean: string = path.split('?')[0];
    const idx: number = clean.lastIndexOf('/');
    return idx >= 0 ? clean.substring(idx + 1) : clean;
  }

  private static copyUriToPath(srcUri: string, destPath: string): void {
    const file = fs.openSync(srcUri, fs.OpenMode.READ_ONLY);
    try {
      fs.copyFileSync(file.fd, destPath);
    } finally {
      fs.closeSync(file);
    }
  }

  private static copyPathToUri(srcPath: string, destUri: string): void {
    const file = fs.openSync(destUri, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      fs.copyFileSync(srcPath, file.fd);
    } finally {
      fs.closeSync(file);
    }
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
    let files: string[] = [];
    try {
      files = fs.listFileSync(outDir);
    } catch (e) {
      files = [];
    }
    return { outDir: outDir, files: files };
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