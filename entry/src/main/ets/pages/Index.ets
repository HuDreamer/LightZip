import { common } from '@kit.AbilityKit';
import { picker } from '@kit.CoreFileKit';
import { ZipService, ExtractResult } from '../service/ZipService';

@Entry
@Component
struct Index {
  @State status: string = '就绪';
  @State busy: boolean = false;
  @State resultFiles: string[] = [];
  @State lastOutDir: string = '';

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
      this.resultFiles = [];
      this.status = '正在解压…';
      const res: ExtractResult = await ZipService.extractZip(this.getCtx(), uris[0]);
      this.lastOutDir = res.outDir;
      this.resultFiles = res.files;
      this.status = `解压完成，共 ${res.files.length} 项`;
      this.showToast('解压完成');
    } catch (e) {
      this.status = '解压失败：' + JSON.stringify(e);
      this.showToast('解压失败');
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

      Scroll() {
        Column({ space: 16 }) {
          Column() {
            Text('解压 ZIP')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Text('选择一个 .zip 文件，解压到本地')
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

          if (this.resultFiles.length > 0) {
            Column() {
              Text('解压结果')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1A1A1A')
              ForEach(this.resultFiles, (f: string) => {
                Text(f)
                  .fontSize(13)
                  .fontColor('#444444')
                  .margin({ top: 6 })
                  .width('100%')
              })
              Text(`输出目录：${this.lastOutDir}`)
                .fontSize(11)
                .fontColor('#AAAAAA')
                .margin({ top: 10 })
                .width('100%')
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