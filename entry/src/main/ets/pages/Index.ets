import { common } from '@kit.AbilityKit';
import { picker } from '@kit.CoreFileKit';
import { ZipService, FileInfo, ExtractResult } from '../service/ZipService';

@Entry
@Component
struct Index {
  @State status: string = '就绪';
  @State busy: boolean = false;
  @State resultFiles: FileInfo[] = [];
  @State lastOutDir: string = '';
  @State hasResult: boolean = false;

  private getCtx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private showToast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg });
  }

  async onExtract(): Promise<void> {
    if (this.busy) {
      return;
    }
    try {
      const documentPicker = new picker.DocumentViewPicker(this.getCtx());
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.zip'];
      const uris: string[] = await documentPicker.select(options);
      if (!uris || uris.length === 0) {
        return;
      }
      this.busy = true;
      this.hasResult = false;
      this.status = '正在解压…';
      const res: ExtractResult = await ZipService.extractZip(this.getCtx(), uris[0]);
      this.lastOutDir = res.outDir;
      this.resultFiles = res.files;
      this.hasResult = true;
      let fileCount: number = 0;
      for (const f of res.files) {
        if (!f.isDir) {
          fileCount++;
        }
      }
      this.status = `解压完成，共 ${fileCount} 个文件`;
      this.showToast('解压完成');
    } catch (e) {
      const errMsg: string = e instanceof Error ? e.message : JSON.stringify(e);
      this.status = '解压失败：' + errMsg;
      this.showToast('解压失败');
    } finally {
      this.busy = false;
    }
  }

  async onExport(): Promise<void> {
    if (this.busy || !this.hasResult) {
      return;
    }
    try {
      const ctx = this.getCtx();
      const documentPicker = new picker.DocumentViewPicker(ctx);
      const filePaths: string[] = ZipService.getFilePaths(this.lastOutDir, this.resultFiles);
      const fileNames: string[] = ZipService.getFileNames(this.resultFiles);
      if (filePaths.length === 0) {
        this.showToast('没有可导出的文件');
        return;
      }
      const saveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = fileNames;
      const outUris: string[] = await documentPicker.save(saveOptions);
      if (!outUris || outUris.length === 0) {
        return;
      }
      this.busy = true;
      this.status = '正在导出…';
      for (let i = 0; i < filePaths.length; i++) {
        ZipService.copyPathToUri(filePaths[i], outUris[i]);
      }
      this.status = `已导出 ${filePaths.length} 个文件`;
      this.showToast('导出完成');
    } catch (e) {
      this.status = '导出失败：' + JSON.stringify(e);
      this.showToast('导出失败');
    } finally {
      this.busy = false;
    }
  }

  async onCompress(): Promise<void> {
    if (this.busy) {
      return;
    }
    try {
      const ctx = this.getCtx();
      const documentPicker = new picker.DocumentViewPicker(ctx);
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 20;
      const uris: string[] = await documentPicker.select(options);
      if (!uris || uris.length === 0) {
        return;
      }
      const saveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [`archive_${Date.now()}.zip`];
      const outUris: string[] = await documentPicker.save(saveOptions);
      if (!outUris || outUris.length === 0) {
        return;
      }
      this.busy = true;
      this.status = '正在压缩…';
      await ZipService.compressUris(ctx, uris, outUris[0]);
      this.status = '压缩完成，已保存';
      this.showToast('压缩完成');
    } catch (e) {
      this.status = '压缩失败：' + JSON.stringify(e);
      this.showToast('压缩失败');
    } finally {
      this.busy = false;
    }
  }

  build() {
    Column() {
      Column() {
        Text('轻压')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
        Text('本地压缩 · 无需登录 · 无广告')
          .fontSize(13)
          .fontColor('#8A8A8A')
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ left: 24, right: 24, top: 20, bottom: 12 })

      if (this.busy) {
        Progress({ value: 0, type: ProgressType.Linear })
          .width('90%')
          .color('#4A6CF7')
          .backgroundColor('#E8EAF6')
          .margin({ top: 8, bottom: 8 })
      }

      Scroll() {
        Column({ space: 16 }) {
          Column() {
            Text('解压 ZIP')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Text('选择一个 .zip 文件，解压并查看内容')
              .fontSize(12)
              .fontColor('#8A8A8A')
              .margin({ top: 6 })
            Button('选择 ZIP 文件')
              .width('100%')
              .height(44)
              .margin({ top: 16 })
              .enabled(!this.busy)
              .onClick(() => {
                this.onExtract();
              })
          }
          .alignItems(HorizontalAlign.Start)
          .padding(20)
          .borderRadius(16)
          .backgroundColor('#F5F7FB')
          .width('100%')

          Column() {
            Text('压缩为 ZIP')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Text('选择多个文件，打包成一个 .zip')
              .fontSize(12)
              .fontColor('#8A8A8A')
              .margin({ top: 6 })
            Button('选择文件并压缩')
              .width('100%')
              .height(44)
              .margin({ top: 16 })
              .enabled(!this.busy)
              .onClick(() => {
                this.onCompress();
              })
          }
          .alignItems(HorizontalAlign.Start)
          .padding(20)
          .borderRadius(16)
          .backgroundColor('#F5F7FB')
          .width('100%')

          Column() {
            Text('状态')
              .fontSize(13)
              .fontColor('#8A8A8A')
            Text(this.status)
              .fontSize(14)
              .fontColor('#333333')
              .margin({ top: 6 })
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(16)
          .borderRadius(12)
          .backgroundColor('#FFFFFF')

          if (this.hasResult) {
            Column() {
              Row() {
                Text('解压结果')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#1A1A1A')
                Blank()
                Button('导出到...')
                  .height(32)
                  .fontSize(13)
                  .enabled(!this.busy)
                  .onClick(() => {
                    this.onExport();
                  })
              }
              .width('100%')

              List() {
                ForEach(this.resultFiles, (f: FileInfo) => {
                  ListItem() {
                    Row() {
                      Text(f.name)
                        .fontSize(13)
                        .fontColor(f.isDir ? '#888888' : '#444444')
                        .fontWeight(f.isDir ? FontWeight.Medium : FontWeight.Normal)
                        .layoutWeight(1)
                      if (!f.isDir) {
                        Text(ZipService.formatSize(f.size))
                          .fontSize(11)
                          .fontColor('#AAAAAA')
                      }
                    }
                    .width('100%')
                    .height(36)
                  }
                })
              }
              .width('100%')
              .divider({ strokeWidth: 0.5, color: '#EEEEEE' })
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(16)
            .borderRadius(12)
            .backgroundColor('#FFFFFF')
          }
        }
        .padding({ left: 24, right: 24, bottom: 32 })
        .width('100%')
      }
      .layoutWeight(1)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}