param(
  [Parameter(Mandatory = $true, Position = 0)]
  [string]$CertPath,
  [switch]$All
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $CertPath)) {
  throw "找不到证书文件: $CertPath"
}

function Resolve-Java {
  $candidates = @(
    (Join-Path $env:DEVECO_HOME 'jbr\bin\java.exe'),
    'D:\Program Files\Huawei\DevEco Studio\jbr\bin\java.exe',
    'C:\Program Files\Huawei\DevEco Studio\jbr\bin\java.exe',
    (Join-Path $env:JAVA_HOME 'bin\java.exe')
  ) | Where-Object { $_ -and (Test-Path $_) }

  if ($candidates.Count -gt 0) {
    return $candidates[0]
  }

  $cmd = Get-Command java -ErrorAction SilentlyContinue
  if ($cmd) {
    return $cmd.Source
  }
  throw '找不到 java。请安装 JDK，或设置 DEVECO_HOME 指向 DevEco Studio。'
}

$java = Resolve-Java
$src = Join-Path $env:TEMP 'CertInfoDump.java'
$code = @'
import java.io.*;
import java.security.MessageDigest;
import java.security.cert.CertificateFactory;
import java.security.cert.X509Certificate;
import java.util.*;

public class CertInfoDump {
  public static void main(String[] args) throws Exception {
    CertificateFactory cf = CertificateFactory.getInstance("X.509");
    Collection<? extends java.security.cert.Certificate> list;
    try (InputStream in = new FileInputStream(args[0])) {
      list = cf.generateCertificates(in);
    }
    int i = 0;
    for (java.security.cert.Certificate cert : list) {
      X509Certificate c = (X509Certificate) cert;
      byte[] der = c.getEncoded();
      System.out.println("CERT\t" + i + "\t" + c.getSubjectX500Principal().getName()
        + "\t" + c.getIssuerX500Principal().getName()
        + "\t" + c.getNotBefore().toInstant() + "\t" + c.getNotAfter().toInstant()
        + "\t" + hex(MessageDigest.getInstance("MD5").digest(der), true)
        + "\t" + hex(MessageDigest.getInstance("MD5").digest(der), false)
        + "\t" + hex(MessageDigest.getInstance("SHA-256").digest(der), false)
        + "\t" + c.getPublicKey().getAlgorithm()
        + "\t" + Base64.getEncoder().encodeToString(c.getPublicKey().getEncoded()));
      i++;
    }
  }

  static String hex(byte[] b, boolean colon) {
    StringBuilder sb = new StringBuilder();
    for (int i = 0; i < b.length; i++) {
      if (i > 0 && colon) sb.append(':');
      sb.append(String.format("%02X", b[i]));
    }
    return sb.toString();
  }
}
'@
[System.IO.File]::WriteAllText($src, $code, (New-Object System.Text.UTF8Encoding($false)))

$prevOut = [Console]::OutputEncoding
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$out = & $java '-Dfile.encoding=UTF-8' $src (Resolve-Path $CertPath).Path 2>&1
[Console]::OutputEncoding = $prevOut
if ($LASTEXITCODE -ne 0) {
  throw ($out -join "`n")
}

$rows = @()
foreach ($line in $out) {
  if ($line -notmatch '^CERT\t') { continue }
  $p = $line -split "`t"
  $rows += [pscustomobject]@{
    Index   = [int]$p[1]
    Subject = $p[2]
    Issuer  = $p[3]
    NotBefore = $p[4]
    NotAfter  = $p[5]
    Md5Colon  = $p[6]
    Md5       = $p[7]
    Sha256    = $p[8]
    KeyAlg    = $p[9]
    PublicKey = $p[10]
  }
}

if ($rows.Count -eq 0) {
  throw '证书里没有解析到 X.509 证书。'
}

function Show-Cert($c, [bool]$Highlight) {
  $mark = if ($Highlight) { '（叶子证书，填写备案用这组）' } else { '' }
  $subjectText = $c.Subject
  if ($subjectText -match [char]0xFFFD) {
    if ($subjectText -match 'Development') {
      $subjectText = 'Huawei 开发证书（Development）— 主题含中文字符，请在 AGC 证书页查看完整信息'
    } elseif ($subjectText -match 'Release') {
      $subjectText = 'Huawei 发布证书（Release）— 主题含中文字符，请在 AGC 证书页查看完整信息'
    } else {
      $subjectText = '(主题含非 ASCII 字符，以 AGC 证书管理页为准)'
    }
  }
  Write-Host ""
  Write-Host "证书 [$($c.Index)] $mark" -ForegroundColor $(if ($Highlight) { 'Green' } else { 'DarkGray' })
  Write-Host "  主题    : $subjectText"
  Write-Host "  颁发者  : $($c.Issuer)"
  Write-Host "  有效期  : $($c.NotBefore) ~ $($c.NotAfter)"
  Write-Host "  算法    : $($c.KeyAlg)"
  Write-Host "  签名MD5 : $($c.Md5Colon)" -ForegroundColor Yellow
  Write-Host "  MD5(无冒号): $($c.Md5)" -ForegroundColor Yellow
  Write-Host "  公钥    : $($c.PublicKey)" -ForegroundColor Yellow
  Write-Host "  SHA-256 : $($c.Sha256)"
}

$bundleName = '(未找到)'
$appJson5 = Join-Path (Split-Path -Parent $PSScriptRoot) 'AppScope/app.json5'
if (Test-Path $appJson5) {
  $m = Select-String -Path $appJson5 -Pattern '"bundleName"\s*:\s*"([^"]+)"'
  if ($m -and $m.Matches.Count -gt 0) {
    $bundleName = $m.Matches[0].Groups[1].Value
  }
}

Write-Host "证书文件: $((Resolve-Path $CertPath).Path)"
Write-Host "证书链  : $($rows.Count) 张"
Write-Host "App 包名: $bundleName" -ForegroundColor Cyan

if ($All) {
  foreach ($r in $rows) { Show-Cert $r $false }
} else {
  $leaf = $rows[$rows.Count - 1]
  Show-Cert $leaf $true
}

$leafCert = $rows[$rows.Count - 1]
Write-Host ""
Write-Host "—— 备案填写 ——" -ForegroundColor Cyan
Write-Host "App包名 : $bundleName"
Write-Host "公钥    : $($leafCert.PublicKey)"
Write-Host "签名MD5 : $($leafCert.Md5)"

if ($leafCert.Subject -match 'Development|Debug') {
  Write-Host ""
  Write-Host "⚠ 这是调试/开发证书，不能用于华为应用市场上架，也不要用于应用备案。" -ForegroundColor Red
  Write-Host "  请先在 AGC（AppGallery Connect）申请发布证书与发布 Profile，" -ForegroundColor Red
  Write-Host "  用发布证书构建 Release HAP 后，再用本脚本读取发布证书的 .cer。" -ForegroundColor Red
}
