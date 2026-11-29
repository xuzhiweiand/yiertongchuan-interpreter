import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';

/** Alias prefix keeps our entries namespaced inside the system asset store. */
const ALIAS_PREFIX: string = 'com.yiertongchuan.interpreter.';
const CODE_NOT_FOUND: number = 24000002;

const encoder: util.TextEncoder = new util.TextEncoder();
const decoder: util.TextDecoder = new util.TextDecoder('utf-8');

/**
 * 敏感配置（API Key / Secret Key）的安全存储。
 *
 * 数据交给系统 Asset Store：落盘时由系统用 TEE 里的密钥加密，应用只能按别名取回明文，
 * 无法导出主密钥，也无法被其他应用读取。普通配置（方向、语速等）仍放在 Preferences。
 */
export class SecretStore {
  private static aliasOf(name: string): Uint8Array {
    return encoder.encodeInto(ALIAS_PREFIX + name);
  }

  /** 写入（覆盖）一条密钥。 */
  static put(name: string, value: string): void {
    const attributes: asset.AssetMap = new Map();
    attributes.set(asset.Tag.ALIAS, SecretStore.aliasOf(name));
    attributes.set(asset.Tag.SECRET, encoder.encodeInto(value));
    attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);

    SecretStore.remove(name);
    asset.addSync(attributes);
  }

  /** 读取一条密钥；不存在时返回空串。 */
  static get(name: string): string {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, SecretStore.aliasOf(name));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);

    let rows: Array<asset.AssetMap> = [];
    try {
      rows = asset.querySync(query);
    } catch (e) {
      const error = e as BusinessError;
      if (error.code === CODE_NOT_FOUND) {
        return '';
      }
      throw e as Error;
    }
    if (rows.length === 0) {
      return '';
    }
    const value = rows[0].get(asset.Tag.SECRET);
    if (value === undefined) {
      return '';
    }
    return decoder.decodeToString(value as Uint8Array);
  }

  /** 删除一条密钥（不存在时静默忽略）。 */
  static remove(name: string): void {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, SecretStore.aliasOf(name));
    try {
      asset.removeSync(query);
    } catch (e) {
      const error = e as BusinessError;
      if (error.code !== CODE_NOT_FOUND) {
        throw e as Error;
      }
    }
  }
}
