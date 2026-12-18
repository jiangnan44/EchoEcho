import { TapGuard } from './TapGuard';
import { countdown, ListeningDefaults, PLAYBACK_RATES, readAmount, sleepLabel, SleepTimer, speedLabel } from '../playback/ListeningOptions';

@CustomDialog
struct SpeedDialog {
  private taps: TapGuard = new TapGuard();
  controller: CustomDialogController;
  rate: number = 1;
  select: (value: number) => void = () => {};

  build() {
    Column({ space: 12 }) {
      Text('原声倍速').fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Scroll() {
        Column({ space: 4 }) {
          ForEach(PLAYBACK_RATES, (value: number) => {
            Button(speedLabel(value), { type: ButtonType.Normal })
              .width('100%').height(44).borderRadius(14).fontSize(17)
              .fontWeight(value === this.rate ? FontWeight.Bold : FontWeight.Medium)
              .backgroundColor(value === this.rate ? $r('app.color.pine') : Color.Transparent)
              .fontColor(value === this.rate ? $r('app.color.on_pine') : $r('app.color.ink'))
              .accessibilityText(speedLabel(value) + (value === this.rate ? '，已选中' : ''))
              .onClick(this.taps.wrap('speed:' + value, () => {
                this.controller.close();
                if (value !== this.rate) {
                  this.select(value);
                }
              }))
          }, (value: number) => value.toString())
        }.width('100%')
      }.width('100%').constraintSize({ maxHeight: 336 }).flexShrink(1)
      Button('取消').width('100%').height(44).fontColor($r('app.color.pine'))
        .backgroundColor($r('app.color.tint')).onClick(this.taps.wrap('cancel', (): void => { this.controller.close(); }))
    }.width('calc(100% - 48vp)').constraintSize({ maxWidth: 380, maxHeight: '90%' })
    .padding(22).backgroundColor($r('app.color.paper')).borderRadius(26)
  }
}

@Component
struct OptionChip {
  private taps: TapGuard = new TapGuard();
  @Prop label: string;
  @Prop description: string;
  @Prop active: boolean = false;
  icon: Resource = $r('sys.symbol.repeat');
  action: () => void = () => {};

  build() {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 4 }) {
        SymbolGlyph(this.icon).fontSize(16)
          .fontColor([this.active ? $r('app.color.on_pine') : $r('app.color.pine')])
        Text(this.label).fontSize(14).fontWeight(FontWeight.Medium).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor(this.active ? $r('app.color.on_pine') : $r('app.color.pine'))
      }.padding({ left: 9, right: 9 })
    }.height(36).backgroundColor(this.active ? $r('app.color.pine') : $r('app.color.tint'))
    .accessibilityText(this.description).onClick(this.taps.wrap('option', this.action))
  }
}

@Component
export struct SpeedChip {
  @Prop rate: number = 1;
  select: (value: number) => void = () => {};
  private dialog: CustomDialogController = new CustomDialogController({
    builder: SpeedDialog({ rate: this.rate, select: (value: number) => this.select(value) }),
    alignment: DialogAlignment.Center,
    customStyle: true
  });

  build() {
    OptionChip({
      label: speedLabel(this.rate),
      description: '原声倍速 ' + speedLabel(this.rate),
      active: this.rate !== 1, icon: $r('sys.symbol.gauge_with_dots_needle_33percent'),
      action: (): void => this.dialog.open()
    })
  }
}

@CustomDialog
struct AmountDialog {
  private taps: TapGuard = new TapGuard();
  controller: CustomDialogController;
  timer: boolean = false;
  defaultsOnly: boolean = false;
  stop?: () => void;
  confirm: (amount: number) => void = () => {};
  @State input: string = '';

  private hint(): string {
    if (this.timer) {
      return this.defaultsOnly ? '分钟数须为 5 的倍数。保存后，在播放器中手动开启定时。' :
        '分钟数须为 5 的倍数。暂停时继续计时，到时停止播放并退出 EchoEcho。';
    }
    return this.defaultsOnly ? '每篇文章的总播放次数。输入 1 表示只播一遍。' :
      '包含当前这遍。输入 3 共播放 3 遍，以后播放其他文章也会沿用。';
  }

  private accept(): void {
    const value = readAmount(this.input, this.timer);
    if (value !== undefined) {
      this.controller.close();
      this.confirm(value);
    }
  }

  build() {
    Column({ space: 14 }) {
      Text(this.defaultsOnly ? (this.timer ? '默认睡眠时长' : '默认播放次数') : (this.timer ? '睡眠定时' : '重复播放'))
        .fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Text(this.hint())
        .fontSize(14).lineHeight(21).fontColor($r('app.color.secondary'))
      Row({ space: 10 }) {
        TextInput({ text: this.input, placeholder: this.timer ? '例如 15' : '例如 3' })
          .type(InputType.Number).enterKeyType(EnterKeyType.Done)
          .defaultFocus(true).selectAll(true).height(48).layoutWeight(1)
          .fontColor($r('app.color.ink')).backgroundColor($r('app.color.tint'))
          .placeholderColor($r('app.color.secondary')).fontSize(18)
          .accessibilityText(this.timer ? '定时退出的分钟数' : '总播放次数')
          .onChange((value: string) => { this.input = value; })
          .onSubmit(this.taps.wrap('accept', () => this.accept()))
        Text(this.timer ? '分钟' : '次').fontSize(16).fontColor($r('app.color.ink'))
      }.width('100%')
      if (this.input && readAmount(this.input, this.timer) === undefined) {
        Text(this.timer ? '请输入 5、10、15 等正整数' : '请输入大于 0 的整数')
          .fontSize(14).fontColor($r('app.color.pine')).fontWeight(FontWeight.Medium)
      }
      Row({ space: 12 }) {
        Button('取消').layoutWeight(1).height(44)
          .fontColor($r('app.color.pine')).backgroundColor($r('app.color.tint'))
          .onClick(this.taps.wrap('cancel', (): void => { this.controller.close(); }))
        Button(this.defaultsOnly ? '保存' : this.timer ? (this.stop ? '重新计时' : '开始计时') : '确定')
          .layoutWeight(1).height(44).fontColor($r('app.color.on_pine')).backgroundColor($r('app.color.pine'))
          .enabled(readAmount(this.input, this.timer) !== undefined)
          .onClick(this.taps.wrap('accept', () => this.accept()))
      }.width('100%')
      if (this.stop) {
        Button(this.timer ? '关闭定时' : '仅播本遍')
          .width('100%').height(40).fontColor($r('app.color.pine')).backgroundColor(Color.Transparent)
          .onClick(this.taps.wrap('stop', () => {
            this.controller.close();
            this.stop?.();
          }))
      }
    }.width('calc(100% - 48vp)').constraintSize({ maxWidth: 380 })
    .padding(24).backgroundColor($r('app.color.paper')).borderRadius(26)
  }
}

@Component
export struct RepeatChip {
  @Prop total: number;
  setCount: (count: number, remember: boolean) => void = () => {};
  private dialog: CustomDialogController = new CustomDialogController({
    builder: AmountDialog({
      input: this.total.toString(),
      stop: this.total > 1 ? () => this.setCount(1, false) : undefined,
      confirm: (amount: number) => this.setCount(amount, true)
    }),
    alignment: DialogAlignment.Center,
    customStyle: true
  });

  build() {
    OptionChip({
      label: '重复 x ' + this.total,
      description: '重复播放，共 ' + this.total + ' 遍',
      active: this.total > 1,
      action: (): void => this.dialog.open()
    })
  }
}

@Component
export struct SleepChip {
  @Consume listening: ListeningDefaults;
  @Consume sleep: SleepTimer;
  private dialog: CustomDialogController = new CustomDialogController({
    builder: AmountDialog({
      timer: true, input: this.listening.sleepMinutes.toString(),
      stop: this.sleep.seconds > 0 ? () => this.sleep.cancel() : undefined,
      confirm: (amount: number) => {
        if (this.sleep.start(amount)) {
          this.listening.sleepMinutes = amount;
        }
      }
    }),
    alignment: DialogAlignment.Center,
    customStyle: true
  });

  build() {
    OptionChip({
      label: sleepLabel(this.sleep.seconds),
      description: this.sleep.seconds > 0 ? '睡眠定时，剩余 ' + countdown(this.sleep.seconds) : '睡眠定时，未开启',
      active: this.sleep.seconds > 0, icon: $r('sys.symbol.moon'),
      action: (): void => this.dialog.open()
    })
  }
}

@Component
struct PreferenceRow {
  private taps: TapGuard = new TapGuard();
  icon: Resource = $r('sys.symbol.repeat');
  title: string = '';
  @Prop value: string;
  action: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        SymbolGlyph(this.icon).fontSize(21).fontColor([$r('app.color.pine')])
        Text(this.title).fontSize(16).fontColor($r('app.color.ink'))
        Text(this.value).layoutWeight(1).textAlign(TextAlign.End).fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.pine')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(17).fontColor([$r('app.color.secondary')])
      }.width('100%').constraintSize({ minHeight: 52 }).padding({ left: 16, right: 12, top: 10, bottom: 10 })
    }.width('100%').backgroundColor(Color.Transparent).accessibilityText(this.title + '，' + this.value)
    .onClick(this.taps.wrap('preference', this.action))
  }
}

@Component
export struct ListeningSettings {
  @Consume listening: ListeningDefaults;
  private repeatDialog: CustomDialogController = new CustomDialogController({
    builder: AmountDialog({
      defaultsOnly: true, input: this.listening.repeat.toString(),
      confirm: (amount: number) => { this.listening.repeat = amount; }
    }),
    alignment: DialogAlignment.Center,
    customStyle: true
  });
  private speedDialog: CustomDialogController = new CustomDialogController({
    builder: SpeedDialog({
      rate: this.listening.speed, select: (value: number) => { this.listening.speed = value; }
    }),
    alignment: DialogAlignment.Center,
    customStyle: true
  });
  private sleepDialog: CustomDialogController = new CustomDialogController({
    builder: AmountDialog({
      timer: true, defaultsOnly: true, input: this.listening.sleepMinutes.toString(),
      confirm: (amount: number) => { this.listening.sleepMinutes = amount; }
    }),
    alignment: DialogAlignment.Center,
    customStyle: true
  });

  build() {
    Column() {
      Column() {
        PreferenceRow({ icon: $r('sys.symbol.repeat'), title: '播放次数', value: this.listening.repeat + ' 遍',
          action: (): void => this.repeatDialog.open() })
        Divider().color($r('app.color.rule')).margin({ left: 47, right: 16 })
        PreferenceRow({ icon: $r('sys.symbol.gauge_with_dots_needle_33percent'), title: '原声倍速',
          value: speedLabel(this.listening.speed), action: (): void => this.speedDialog.open() })
        Divider().color($r('app.color.rule')).margin({ left: 47, right: 16 })
        PreferenceRow({ icon: $r('sys.symbol.moon'), title: '睡眠时长', value: this.listening.sleepMinutes + ' 分钟',
          action: (): void => this.sleepDialog.open() })
      }.width('100%').backgroundColor($r('app.color.tint')).borderRadius(18).clip(true)
      Text('播放器中的调整会保存到本机。睡眠定时需手动开启。')
        .width('100%').fontSize(13).lineHeight(20).fontColor($r('app.color.secondary')).margin({ top: 8 })
    }.width('100%')
  }
}
