import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { AppSettings, DEFAULT_SETTINGS, Direction } from '../model/Types';
import { SecretStore } from './SecretStore';

const TAG: string = 'EchoSettings';
const PREF_NAME: string = 'echo_settings';
const KEY_SETTINGS: string = 'settings_json';
const SCHEMA_VERSION: number = 2;

/** 需要加密保存的字段名（与 AppSettings 的属性一一对应）。 */
const SECRET_KEYS: string[] = ['baiduAppId', 'baiduKey', 'deepseekKey', 'glmKey', 'customKey',
  'baiduAsrApiKey', 'baiduAsrSecretKey'];

/** 落盘结构：schema 标记新版；settings 中不再包含密钥明文。 */
interface StoredSettings {
  schema: number;
  settings: AppSettings;
}

/**
 * 设置的读写。
 *
 * - 普通配置：JSON 存在 Preferences（`echo_settings / settings_json`）。
 * - 密钥：交给系统 Asset Store 加密存储（见 SecretStore），Preferences 里只留空字段。
 * - 兼容旧版本：旧 JSON 里内联的明文密钥会在加载时迁移到 Asset Store，并重写为无密钥明文。
 */
export class SettingsService {
  private static current: AppSettings = SettingsService.cloneDefaults();
  private static prefs: preferences.Preferences | null = null;
  /** 上一次保存是否成功（界面据此提示，而不是无条件弹「已保存」）。 */
  private static lastError: string = '';

  private static cloneDefaults(): AppSettings {
    return {
      direction: DEFAULT_SETTINGS.direction,
      provider: DEFAULT_SETTINGS.provider,
      baiduAppId: DEFAULT_SETTINGS.baiduAppId,
      baiduKey: DEFAULT_SETTINGS.baiduKey,
      deepseekKey: DEFAULT_SETTINGS.deepseekKey,
      glmKey: DEFAULT_SETTINGS.glmKey,
      customBaseUrl: DEFAULT_SETTINGS.customBaseUrl,
      customModel: DEFAULT_SETTINGS.customModel,
      customKey: DEFAULT_SETTINGS.customKey,
      baiduAsrApiKey: DEFAULT_SETTINGS.baiduAsrApiKey,
      baiduAsrSecretKey: DEFAULT_SETTINGS.baiduAsrSecretKey,
      voiceSpeed: DEFAULT_SETTINGS.voiceSpeed,
      autoStart: DEFAULT_SETTINGS.autoStart,
      backgroundMode: DEFAULT_SETTINGS.backgroundMode,
      speakTranslation: DEFAULT_SETTINGS.speakTranslation
    };
  }

  static async load(context: common.Context): Promise<void> {
    try {
      SettingsService.prefs = await preferences.getPreferences(context, PREF_NAME);
      const raw: preferences.ValueType = await SettingsService.prefs.get(KEY_SETTINGS, '');
      if (typeof raw === 'string' && raw.length > 0) {
        SettingsService.current = SettingsService.normalize(SettingsService.unwrap(raw));
      }
    } catch (e) {
      // 读取失败时使用默认值，不影响启动。
    }
    await SettingsService.migrateInlineSecrets();
    SettingsService.loadSecrets();
    hilog.info(0x0000, TAG, 'settings loaded, encrypted secrets=%{public}d', SettingsService.countSecrets());
  }

  /** 兼容新版 `{schema, settings}` 与旧版直接存 AppSettings。 */
  private static unwrap(raw: string): AppSettings {
    try {
      const envelope = JSON.parse(raw) as StoredSettings;
      if (envelope.settings !== undefined && envelope.settings !== null) {
        return envelope.settings;
      }
      const legacy = JSON.parse(raw) as AppSettings;
      return legacy;
    } catch (e) {
      return SettingsService.cloneDefaults();
    }
  }

  /** 旧版本把明文密钥写进了 Preferences：搬到安全存储后重写配置文件。 */
  private static async migrateInlineSecrets(): Promise<void> {
    const current: AppSettings = SettingsService.current;
    if (!SettingsService.hasInlineSecrets(current)) {
      return;
    }
    try {
      SettingsService.putSecrets(current);
      await SettingsService.writePrefs(current);
      hilog.info(0x0000, TAG, 'migrated inline secrets to asset store');
    } catch (e) {
      // 迁移失败就保留旧数据，避免丢失。
    }
  }

  private static hasInlineSecrets(s: AppSettings): boolean {
    return s.baiduAppId.length > 0 || s.baiduKey.length > 0 || s.deepseekKey.length > 0 ||
      s.glmKey.length > 0 || s.customKey.length > 0 ||
      s.baiduAsrApiKey.length > 0 || s.baiduAsrSecretKey.length > 0;
  }

  private static loadSecrets(): void {
    for (let i = 0; i < SECRET_KEYS.length; i++) {
      const key: string = SECRET_KEYS[i];
      try {
        const value: string = SecretStore.get(key);
        // 安全存储里没有、但旧配置里还有明文时保留旧值，避免迁移失败反而丢数据。
        if (value.length > 0 || SettingsService.getSecret(SettingsService.current, key).length === 0) {
          SettingsService.setSecret(SettingsService.current, key, value);
        }
      } catch (e) {
        // 安全存储不可用时保持内存中的值（至少本次运行可用）。
      }
    }
  }

  private static putSecrets(s: AppSettings): void {
    for (let i = 0; i < SECRET_KEYS.length; i++) {
      const key: string = SECRET_KEYS[i];
      const value: string = SettingsService.getSecret(s, key);
      if (value.length === 0) {
        SecretStore.remove(key);
      } else {
        SecretStore.put(key, value);
      }
    }
  }

  private static getSecret(s: AppSettings, key: string): string {
    if (key === 'baiduAppId') {
      return s.baiduAppId;
    }
    if (key === 'baiduKey') {
      return s.baiduKey;
    }
    if (key === 'deepseekKey') {
      return s.deepseekKey;
    }
    if (key === 'glmKey') {
      return s.glmKey;
    }
    if (key === 'customKey') {
      return s.customKey;
    }
    if (key === 'baiduAsrApiKey') {
      return s.baiduAsrApiKey;
    }
    return s.baiduAsrSecretKey;
  }

  private static setSecret(s: AppSettings, key: string, value: string): void {
    if (key === 'baiduAppId') {
      s.baiduAppId = value;
    } else if (key === 'baiduKey') {
      s.baiduKey = value;
    } else if (key === 'deepseekKey') {
      s.deepseekKey = value;
    } else if (key === 'glmKey') {
      s.glmKey = value;
    } else if (key === 'customKey') {
      s.customKey = value;
    } else if (key === 'baiduAsrApiKey') {
      s.baiduAsrApiKey = value;
    } else if (key === 'baiduAsrSecretKey') {
      s.baiduAsrSecretKey = value;
    }
  }

  private static normalize(raw: AppSettings): AppSettings {
    const result: AppSettings = SettingsService.cloneDefaults();
    if (raw.direction === 'en-zh' || raw.direction === 'zh-en') {
      result.direction = raw.direction as Direction;
    }
    if (raw.provider === 'baidu' || raw.provider === 'deepseek' || raw.provider === 'mymemory' ||
      raw.provider === 'glm' || raw.provider === 'custom') {
      result.provider = raw.provider;
    }
    if (typeof raw.baiduAppId === 'string') {
      result.baiduAppId = raw.baiduAppId;
    }
    if (typeof raw.baiduKey === 'string') {
      result.baiduKey = raw.baiduKey;
    }
    if (typeof raw.deepseekKey === 'string') {
      result.deepseekKey = raw.deepseekKey;
    }
    if (typeof raw.glmKey === 'string') {
      result.glmKey = raw.glmKey;
    }
    if (typeof raw.customBaseUrl === 'string') {
      result.customBaseUrl = raw.customBaseUrl;
    }
    if (typeof raw.customModel === 'string') {
      result.customModel = raw.customModel;
    }
    if (typeof raw.customKey === 'string') {
      result.customKey = raw.customKey;
    }
    if (typeof raw.baiduAsrApiKey === 'string') {
      result.baiduAsrApiKey = raw.baiduAsrApiKey;
    }
    if (typeof raw.baiduAsrSecretKey === 'string') {
      result.baiduAsrSecretKey = raw.baiduAsrSecretKey;
    }
    if (typeof raw.voiceSpeed === 'number' && raw.voiceSpeed >= 0.8 && raw.voiceSpeed <= 1.5) {
      result.voiceSpeed = raw.voiceSpeed;
    }
    if (typeof raw.autoStart === 'boolean') {
      result.autoStart = raw.autoStart;
    }
    if (typeof raw.backgroundMode === 'boolean') {
      result.backgroundMode = raw.backgroundMode;
    }
    if (typeof raw.speakTranslation === 'boolean') {
      result.speakTranslation = raw.speakTranslation;
    }
    return result;
  }

  private static countSecrets(): number {
    let count: number = 0;
    for (let i = 0; i < SECRET_KEYS.length; i++) {
      if (SettingsService.getSecret(SettingsService.current, SECRET_KEYS[i]).length > 0) {
        count++;
      }
    }
    return count;
  }

  static get(): AppSettings {
    return SettingsService.current;
  }

  static getLastError(): string {
    return SettingsService.lastError;
  }

  private static toStoredJson(s: AppSettings): string {
    // 落盘前清空密钥字段：它们只进安全存储。
    const stored: AppSettings = {
      direction: s.direction,
      provider: s.provider,
      baiduAppId: '',
      baiduKey: '',
      deepseekKey: '',
      glmKey: '',
      customBaseUrl: s.customBaseUrl,
      customModel: s.customModel,
      customKey: '',
      baiduAsrApiKey: '',
      baiduAsrSecretKey: '',
      voiceSpeed: s.voiceSpeed,
      autoStart: s.autoStart,
      backgroundMode: s.backgroundMode,
      speakTranslation: s.speakTranslation
    };
    const file: StoredSettings = { schema: SCHEMA_VERSION, settings: stored };
    return JSON.stringify(file);
  }

  private static async writePrefs(s: AppSettings): Promise<void> {
    if (SettingsService.prefs === null) {
      throw new Error('preferences unavailable');
    }
    await SettingsService.prefs.put(KEY_SETTINGS, SettingsService.toStoredJson(s));
    await SettingsService.prefs.flush();
  }

  /** 保存设置；返回 false 表示没有真正落盘，界面应提示失败。 */
  static async save(next: AppSettings): Promise<boolean> {
    const normalized: AppSettings = SettingsService.normalize(next);
    SettingsService.lastError = '';
    try {
      SettingsService.putSecrets(normalized);
    } catch (e) {
      SettingsService.lastError = '安全存储不可用，密钥未保存';
      hilog.error(0x0000, TAG, 'save failed: asset store unavailable');
      return false;
    }
    try {
      await SettingsService.writePrefs(normalized);
    } catch (e) {
      SettingsService.lastError = '本地配置写入失败';
      hilog.error(0x0000, TAG, 'save failed: preferences write error');
      return false;
    }
    SettingsService.current = normalized;
    hilog.info(0x0000, TAG, 'settings saved, encrypted secrets=%{public}d', SettingsService.countSecrets());
    return true;
  }

  /** 导出为可备份的 JSON（含密钥明文，仅用于用户主动备份）。 */
  static exportJson(): string {
    const payload: StoredSettings = { schema: SCHEMA_VERSION, settings: SettingsService.current };
    return JSON.stringify(payload);
  }

  /** 解析导入的 JSON；格式不对返回 null。 */
  static parseImport(text: string): AppSettings | null {
    try {
      if (text.length === 0 || text.indexOf('"settings"') < 0) {
        return null;
      }
      const parsed = JSON.parse(text) as StoredSettings;
      if (parsed.settings === undefined || parsed.settings === null) {
        return null;
      }
      return SettingsService.normalize(parsed.settings);
    } catch (e) {
      return null;
    }
  }
}
