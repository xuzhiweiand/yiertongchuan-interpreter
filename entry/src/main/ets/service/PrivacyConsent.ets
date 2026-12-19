import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

const PREF_NAME: string = 'echo_privacy';
const KEY_CONSENT: string = 'consent_version';

/** 当前隐私政策版本；政策有实质性变更时递增，用户需重新同意。 */
export const PRIVACY_VERSION: string = '1.0';

/** 隐私政策在线地址（GitHub Pages，仓库公开后可用）。 */
export const PRIVACY_URL: string =
  'https://xuzhiweiand.github.io/yiertongchuan-interpreter/privacy/privacy-policy.html';

/**
 * 隐私政策同意状态。
 * 首次启动时必须由用户在弹窗中主动点击“同意并继续”才会写入；未同意前不申请任何敏感权限。
 */
export class PrivacyConsent {
  private static prefs: preferences.Preferences | null = null;
  private static agreed: boolean = false;

  static async load(context: common.Context): Promise<void> {
    try {
      PrivacyConsent.prefs = await preferences.getPreferences(context, PREF_NAME);
      const raw: preferences.ValueType = await PrivacyConsent.prefs.get(KEY_CONSENT, '');
      PrivacyConsent.agreed = typeof raw === 'string' && raw === PRIVACY_VERSION;
    } catch (e) {
      PrivacyConsent.agreed = false;
    }
  }

  static isAgreed(): boolean {
    return PrivacyConsent.agreed;
  }

  static async agree(): Promise<boolean> {
    try {
      if (PrivacyConsent.prefs === null) {
        return false;
      }
      await PrivacyConsent.prefs.put(KEY_CONSENT, PRIVACY_VERSION);
      await PrivacyConsent.prefs.flush();
      PrivacyConsent.agreed = true;
      return true;
    } catch (e) {
      return false;
    }
  }
}
