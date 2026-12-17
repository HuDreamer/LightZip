import { zlib } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';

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

  static tryFixGbkName(garbledName: string): string {
    try {
      const encoder: util.TextEncoder = util.TextEncoder.create('utf-8');
      const bytes: Uint8Array = encoder.encodeInto(garbledName);
      const decoder: util.TextDecoder = util.TextDecoder.create('gbk');
      const fixed: string = decoder.decodeToString(bytes);
      if (fixed.length > 0 && fixed !== garbledName) {
        let hasChinese: boolean = false;
        for (let i = 0; i < fixed.length; i++) {
          const code: number = fixed.charCodeAt(i);
          if (code >= 0x4E00 && code <= 0x9FFF) {
            hasChinese = true;
            break;
          }
        }
        if (hasChinese) {
          return fixed;
        }
      }
      return garbledName;
    } catch (e) {
      return garbledName;
    }
  }

  private static copyUriToPath(srcUri: string, destPath: string): void {
    const srcFile: fs.File = fs.openSync(srcUri, fs.OpenMode.READ_ONLY);
    const destFile: fs.File = fs.openSync(destPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      fs.copyFileSync(srcFile.fd, destFile.fd);
    } finally {
      fs.closeSync(srcFile);
      fs.closeSync(destFile);
    }
  }

  static copyPathToUri(srcPath: string, destUri: string): void {
    const destFile: fs.File = fs.openSync(destUri, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      const srcFile: fs.File = fs.openSync(srcPath, fs.OpenMode.READ_ONLY);
      try {
        fs.copyFileSync(srcFile.fd, destFile.fd);
      } finally {
        fs.closeSync(srcFile);
      }
    } finally {
      fs.closeSync(destFile);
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

  private static fixAndRenameRecursive(dir: string, base: string): FileInfo[] {
    const result: FileInfo[] = [];
    const items: string[] = fs.listFileSync(dir);
    for (const name of items) {
      const fullPath: string = `${dir}/${name}`;
      const fixedName: string = ZipService.tryFixGbkName(name);
      const relPath: string = base.length > 0 ? `${base}/${fixedName}` : fixedName;
      const st = fs.statSync(fullPath);
      if (st.isDirectory()) {
        result.push({ name: relPath, size: 0, isDir: true });
        if (fixedName !== name) {
          const newPath: string = `${dir}/${fixedName}`;
          try {
            fs.renameSync(fullPath, newPath);
            const sub: FileInfo[] = ZipService.fixAndRenameRecursive(newPath, relPath);
            for (const s of sub) {
              result.push(s);
            }
          } catch (e) {
            const sub: FileInfo[] = ZipService.fixAndRenameRecursive(fullPath, relPath);
            for (const s of sub) {
              result.push(s);
            }
          }
        } else {
          const sub: FileInfo[] = ZipService.fixAndRenameRecursive(fullPath, relPath);
          for (const s of sub) {
            result.push(s);
          }
        }
      } else {
        result.push({ name: relPath, size: st.size, isDir: false });
        if (fixedName !== name) {
          const newPath: string = `${dir}/${fixedName}`;
          try {
            fs.renameSync(fullPath, newPath);
          } catch (e) {
          }
        }
      }
    }
    return result;
  }

  static async extractZip(context: common.Context, zipUri: string): Promise<ExtractResult> {
    const ts: number = Date.now();
    const inZip: string = `${context.cacheDir}/in_${ts}.zip`;
    const outDir: string = `${context.cacheDir}/out_${ts}`;

    try {
      ZipService.copyUriToPath(zipUri, inZip);
    } catch (e) {
      throw new Error(`复制文件失败: ${JSON.stringify(e)}`);
    }

    try {
      fs.mkdirSync(outDir);
    } catch (e) {
    }

    try {
      await zlib.decompressFile(inZip, outDir);
    } catch (e) {
      try {
        fs.unlinkSync(inZip);
      } catch (e2) {
      }
      throw new Error(`解压失败: ${JSON.stringify(e)}`);
    }

    const files: FileInfo[] = ZipService.fixAndRenameRecursive(outDir, '');

    try {
      fs.unlinkSync(inZip);
    } catch (e) {
    }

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
        }
      }
      try {
        fs.unlinkSync(cacheZip);
      } catch (e) {
      }
    }
  }
}