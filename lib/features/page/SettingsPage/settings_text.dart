import '../../../data/model/WalletModel.dart';
import '../../../data/model/CategoryModel.dart';
import 'package:flutter/foundation.dart';
import 'app_labels.dart';

final appLanguage = ValueNotifier<String>('vi');
String tr(String key) => SettingsText(appLanguage.value)(key);

const languages = {
  'vi': 'Tiếng Việt',
  'en': 'English',
  'ja': '日本語',
  'ko': '한국어',
  'zh': '简体中文',
};
const _labels = <String, List<String>>{
  "Trang chủ": ["Home", "ホーム", "홈", "首页"],
  "Thống kê": ["Stats", "統計", "통계", "统计"],
  "Thêm": ["Add", "追加", "추가", "添加"],
  "Cài đặt": ["Settings", "設定", "설정", "设置"],
  "Tất cả": ["All", "すべて", "전체", "全部"],
  "Ví & ngân sách": ["Wallets & budgets", "財布と予算", "지갑 및 예산", "钱包与预算"],
  "Thông báo": ["Notifications", "通知", "알림", "通知"],
  "Bảo mật": ["Security", "セキュリティ", "보안", "安全"],
  "Ứng dụng": ["App", "アプリ", "앱", "应用"],
  "Hỗ trợ": ["Support", "サポート", "지원", "支持"],
  "💳  Tài khoản & Ví": [
    "💳  Accounts & wallets",
    "💳  口座と財布",
    "💳  계정 및 지갑",
    "💳  账户与钱包",
  ],
  "Quản lý ví": ["Manage wallets", "財布の管理", "지갑 관리", "管理钱包"],
  "ví đang hoạt động": ["active wallets", "個の財布", "개의 지갑", "个使用中的钱包"],
  "Danh mục thu chi": ["Categories", "カテゴリー", "카테고리", "收支分类"],
  "Quản lý cả khoản thu và khoản chi": [
    "Income and expense categories",
    "収支の分類",
    "수입 및 지출 분류",
    "管理收入和支出类别",
  ],
  "Ngân sách": ["Budgets", "予算", "예산", "预算"],
  "Thiết lập hạn mức chi tiêu": [
    "Set spending limits",
    "支出上限の設定",
    "지출 한도 설정",
    "设置支出限额",
  ],
  "🔔  Thông báo": ["🔔  Notifications", "🔔  通知", "🔔  알림", "🔔  通知"],
  "Giao dịch mới": ["New transactions", "新しい取引", "새 거래", "新交易"],
  "Hiện trong ứng dụng khi có giao dịch mới": [
    "In-app alerts for new entries",
    "新しい取引をアプリで通知",
    "새 거래를 앱에서 알림",
    "新增交易时在应用内通知",
  ],
  "Cảnh báo ngân sách": ["Budget alerts", "予算アラート", "예산 알림", "预算提醒"],
  "Kiểm tra khi tải giao dịch trong ứng dụng": [
    "Check spending when transactions load",
    "取引の読み込み時に確認",
    "거래를 불러올 때 확인",
    "加载交易时检查支出",
  ],
  "Báo cáo tháng": ["Monthly summary", "月次レポート", "월간 보고서", "月度报告"],
  "Ngày 1 hoặc lần mở ứng dụng tiếp theo": [
    "On the 1st or next app visit",
    "毎月1日または次回起動時",
    "매월 1일 또는 다음 앱 실행 시",
    "每月1日或下次打开应用时",
  ],
  "Mẫu · Không phải dữ liệu thật": [
    "Preview · Example data",
    "サンプルデータ",
    "예시 데이터",
    "示例 · 非真实数据",
  ],
  "Thu nhập": ["Income", "収入", "수입", "收入"],
  "Chi tiêu": ["Expenses", "支出", "지출", "支出"],
  "Chênh lệch": ["Net flow", "収支差額", "순수입", "结余"],
  "Xem báo cáo": ["View summary", "詳細を見る", "보고서 보기", "查看报告"],
  "Chưa có giao dịch thu chi": [
    "No income or expenses",
    "収支なし",
    "수입 및 지출 없음",
    "暂无收支记录",
  ],
  "🔒  Bảo mật & Quyền riêng tư": [
    "🔒  Security & privacy",
    "🔒  セキュリティとプライバシー",
    "🔒  보안 및 개인정보",
    "🔒  安全与隐私",
  ],
  "Chỉ dành cho đăng nhập bằng email và mật khẩu": [
    "Email and password sign-in only",
    "メールとパスワードでのログインのみ",
    "이메일 및 비밀번호 로그인 전용",
    "仅限邮箱和密码登录",
  ],
  "Xác thực sinh trắc học": ["Biometric unlock", "生体認証", "생체 인증", "生物识别"],
  "Mở khóa bằng Face ID": [
    "Unlock with Face ID",
    "Face IDで解除",
    "Face ID로 잠금 해제",
    "使用面容 ID 解锁",
  ],
  "Đã bật trên trình duyệt này": [
    "Enabled in this browser",
    "このブラウザで有効",
    "이 브라우저에서 사용 중",
    "此浏览器已启用",
  ],
  "Chưa bật trên trình duyệt này": [
    "Off in this browser",
    "このブラウザで無効",
    "이 브라우저에서 사용 안 함",
    "此浏览器未启用",
  ],
  "Giải thích khóa thiết bị": [
    "Only for email and password sign-in. When reopening this tab or returning from the background, verify with Face ID, a fingerprint or your device PIN. After signing out, use email or Google.",
    "メールとパスワードでのログインのみ。再開時に端末の顔認証、指紋、PINで確認します。ログアウト後はメールかGoogleでログインしてください。",
    "이메일 및 비밀번호 로그인 전용. 앱을 다시 열 때 얼굴, 지문 또는 기기 PIN을 확인합니다. 로그아웃 후 이메일 또는 Google로 로그인하세요.",
    "仅限邮箱和密码登录。重新打开或从后台返回时，使用面容、指纹或设备密码验证。退出后请用邮箱或 Google 登录。",
  ],
  "Quyền riêng tư sinh trắc học": [
    "This screen lock protects only this browser. The app never receives your face or PIN. Use only on a personal device.",
    "このブラウザのみの画面ロックです。顔画像やPINはアプリに渡りません。個人端末でご利用ください。",
    "이 브라우저만 잠급니다. 앱은 얼굴이나 PIN을 받지 않습니다. 개인 기기에서 사용하세요.",
    "仅锁定本浏览器的界面。应用不会收到面部数据或密码。请仅在个人设备使用。",
  ],
  "Thiết bị chưa hỗ trợ": [
    "Use HTTPS in Safari or Chrome with device unlock enabled.",
    "端末のロックを設定し、SafariかChromeのHTTPSで開いてください。",
    "기기 잠금을 설정한 뒤 Safari 또는 Chrome에서 HTTPS로 여세요.",
    "请开启设备锁并在 Safari 或 Chrome 使用 HTTPS 打开。",
  ],
  "Bật xác thực": ["Enable verification", "認証を有効化", "인증 켜기", "启用验证"],
  "Tắt xác thực": ["Disable verification", "認証を無効化", "인증 끄기", "关闭验证"],
  "Khóa ngay": ["Lock now", "今すぐロック", "지금 잠그기", "立即锁定"],
  "Xác minh chưa thành công": [
    "Verification incomplete. Try again.",
    "認証できません。再試行してください。",
    "인증 실패. 다시 시도하세요.",
    "验证未完成，请重试。",
  ],
  "Xác minh để tiếp tục": [
    "Verify using Face ID, fingerprint or device PIN to continue.",
    "顔認証、指紋、PINで続行してください。",
    "얼굴, 지문 또는 PIN으로 인증하세요.",
    "请使用面容、指纹或设备密码继续。",
  ],
  "Đăng nhập lại bằng email hoặc Google": [
    "Sign in again with email or Google",
    "メールまたはGoogleで再ログイン",
    "이메일 또는 Google로 다시 로그인",
    "用邮箱或 Google 重新登录",
  ],
  "Ẩn số dư khi mở app": [
    "Hide balance on launch",
    "起動時に残高を隠す",
    "실행 시 잔액 숨기기",
    "启动时隐藏余额",
  ],
  "Che số tiền tại trang chủ": [
    "Mask amounts on Home",
    "ホームの金額を隠す",
    "홈 금액 숨김",
    "隐藏首页金额",
  ],
  "Đổi mật khẩu": ["Change password", "パスワードの変更", "비밀번호 변경", "修改密码"],
  "Phiên đăng nhập": ["Sign-in session", "ログイン情報", "로그인 세션", "登录会话"],
  "Thông tin phiên hiện tại": [
    "View this device and account",
    "現在の端末とアカウント",
    "현재 기기 및 계정",
    "查看当前会话",
  ],
  "⚙️  Ứng dụng": ["⚙️  App", "⚙️  アプリ", "⚙️  앱", "⚙️  应用"],
  "Ngôn ngữ": ["Language", "言語", "언어", "语言"],
  "Áp dụng cho giao diện ứng dụng. Nội dung bạn nhập được giữ nguyên.": [
    "Applies across the app. Your own entries stay unchanged.",
    "アプリ全体に適用します。入力内容は変更されません。",
    "앱 전체에 적용됩니다. 입력 내용은 유지됩니다.",
    "适用于整个应用。您输入的内容保持不变。",
  ],
  "Đơn vị tiền tệ": ["Display currency", "表示通貨", "표시 통화", "显示货币"],
  "Sao lưu dữ liệu": ["Back up data", "バックアップ", "데이터 백업", "备份数据"],
  "Ví, danh mục, ngân sách và giao dịch · JSON": [
    "Wallets, categories, budgets and transactions · JSON",
    "財布・分類・予算・取引 · JSON",
    "지갑, 분류, 예산 및 거래 · JSON",
    "钱包、分类、预算及交易 · JSON",
  ],
  "Xuất dữ liệu": ["Export data", "データ出力", "데이터 내보내기", "导出数据"],
  "Giao dịch theo khoảng ngày · CSV": [
    "Transactions by date · CSV",
    "期間別の取引 · CSV",
    "기간별 거래 · CSV",
    "按日期导出交易 · CSV",
  ],
  "❓  Hỗ trợ": ["❓  Support", "❓  サポート", "❓  지원", "❓  支持"],
  "Trung tâm hỗ trợ": ["Help center", "ヘルプセンター", "고객 지원", "帮助中心"],
  "Đánh giá ứng dụng": ["Rate the app", "アプリの評価", "앱 평가", "评价应用"],
  "Gửi đánh giá và góp ý": [
    "Send rating and feedback",
    "評価とフィードバックを送信",
    "평점 및 의견 보내기",
    "发送评分与反馈",
  ],
  "Về ứng dụng": ["About", "アプリ情報", "앱 정보", "关于应用"],
  "Đăng xuất": ["Sign out", "ログアウト", "로그아웃", "退出登录"],
  "Xoá tài khoản": ["Delete account", "アカウント削除", "계정 삭제", "删除账户"],
  "Hồ sơ cá nhân": ["Personal profile", "プロフィール", "내 프로필", "个人资料"],
  "Họ và tên": ["Full name", "氏名", "이름", "姓名"],
  "Ngày sinh": ["Date of birth", "生年月日", "생년월일", "出生日期"],
  "Số điện thoại": ["Phone number", "電話番号", "전화번호", "电话号码"],
  "Không bắt buộc": ["Optional", "任意", "선택", "可选"],
  "Lưu thay đổi": ["Save changes", "変更を保存", "변경 사항 저장", "保存更改"],
  "Đã lưu thay đổi": ["Changes saved", "保存しました", "저장 완료", "已保存"],
  "Kiểm tra lại thông tin": [
    "Check your input",
    "入力を確認してください",
    "입력 내용을 확인하세요",
    "请检查输入内容",
  ],
  "Không thể lưu. Kiểm tra kết nối và thử lại.": [
    "Could not save. Check your connection and retry.",
    "接続を確認して再試行してください。",
    "연결 확인 후 다시 시도하세요.",
    "无法保存，请检查网络后重试。",
  ],
  "Thử lại": ["Retry", "再試行", "다시 시도", "重试"],
  "Mật khẩu hiện tại": ["Current password", "現在のパスワード", "현재 비밀번호", "当前密码"],
  "Mật khẩu mới": ["New password", "新しいパスワード", "새 비밀번호", "新密码"],
  "Xác nhận mật khẩu": [
    "Confirm new password",
    "パスワードの確認",
    "새 비밀번호 확인",
    "确认密码",
  ],
  "Ít nhất 8 ký tự và khác mật khẩu cũ": [
    "Use at least 8 characters and a different password",
    "8文字以上で現在と異なるもの",
    "기존과 다른 8자 이상",
    "至少8个字符，且与旧密码不同",
  ],
  "Mật khẩu không khớp": [
    "Passwords do not match",
    "一致しません",
    "비밀번호 불일치",
    "两次输入的密码不一致",
  ],
  "Mật khẩu hiện tại không đúng": [
    "Incorrect current password",
    "現在のパスワードが違います",
    "현재 비밀번호가 틀립니다",
    "当前密码不正确",
  ],
  "Đổi mật khẩu trong tài khoản Google đã liên kết.": [
    "Manage your password in your linked Google account.",
    "連携したGoogleアカウントで変更してください。",
    "연결된 Google 계정에서 변경하세요.",
    "请在关联的Google账户中修改密码。",
  ],
  "Đang đăng nhập": ["Signed in", "ログイン中", "로그인 상태", "已登录"],
  "Nền tảng": ["Platform", "プラットフォーム", "플랫폼", "平台"],
  "Đăng nhập gần nhất": ["Last sign-in", "最終ログイン", "최근 로그인", "上次登录"],
  "Phương thức liên kết": ["Linked providers", "連携先", "연결된 로그인 방식", "关联方式"],
  "Đã xác minh": ["Verified", "確認済み", "인증됨", "已验证"],
  "Chưa xác minh": ["Unverified", "未確認", "미인증", "未验证"],
  "Chỉ hiển thị phiên trên thiết bị này.": [
    "Only this device is shown.",
    "この端末のみを表示。",
    "현재 기기만 표시합니다.",
    "仅显示此设备的会话。",
  ],
  "Chỉ quy đổi trên trang chủ. Sổ giao dịch vẫn dùng VND.": [
    "Home display only. Transactions remain in VND.",
    "ホーム表示のみ。取引はVNDのままです。",
    "홈 화면에만 적용되며 거래는 VND로 유지됩니다.",
    "仅换算首页金额。交易仍以越南盾记录。",
  ],
  "Tìm câu hỏi": ["Search help", "ヘルプ検索", "도움말 검색", "搜索问题"],
  "Không tìm thấy câu hỏi": [
    "No matching topics",
    "該当なし",
    "검색 결과 없음",
    "未找到相关问题",
  ],
  "Đóng": ["Close", "閉じる", "닫기", "关闭"],
  "Tải ảnh lên": ["Upload photo", "写真を選択", "사진 업로드", "上传照片"],
  "Xoá ảnh": ["Remove photo", "写真を削除", "사진 삭제", "删除照片"],
  "Ảnh đại diện": ["Profile picture", "プロフィール画像", "프로필 사진", "头像"],
  "Chọn ảnh JPG hoặc PNG tối đa 20 MB · 20 MP": [
    "Select JPG or PNG up to 20 MB · 20 MP",
    "20MB・2000万画素以下のJPG・PNG",
    "최대 20MB · 2000만 화소 JPG 또는 PNG",
    "请选择不超过20 MB、2000万像素的JPG或PNG图片",
  ],
  "Xem thông báo": ["View notifications", "通知を見る", "알림 보기", "查看通知"],
  "Ví mới": ["New wallet", "新規財布", "새 지갑", "新增钱包"],
  "Số dư ban đầu": ["Opening balance", "初期残高", "초기 잔액", "初始余额"],
  "Số dư hiện tại": ["Current balance", "現在の残高", "현재 잔액", "当前余额"],
  "Chưa lưu thời gian tạo": [
    "Creation time unavailable",
    "作成日時不明",
    "생성 시간 없음",
    "未记录创建时间",
  ],
  "Chưa có thông báo": ["No notifications", "通知はありません", "알림 없음", "暂无通知"],
  "Chuyển ví": ["Transfer", "振替", "이체", "转账"],
  "Ví không còn trong danh sách": [
    "Wallet unavailable",
    "財布不明",
    "지갑 없음",
    "钱包已不在列表中",
  ],
  "Giao dịch": ["Transactions", "取引", "거래", "交易"],
  "Báo cáo tháng mẫu": [
    "Sample monthly report",
    "月次レポートの例",
    "월간 보고서 예시",
    "月报示例",
  ],
  "Tỷ giá tham khảo": ["Reference rate", "参考レート", "참고 환율", "参考汇率"],
  "Đang dùng tỷ giá đã lưu": [
    "Using cached rate",
    "保存済みレート",
    "저장된 환율 사용",
    "正在使用缓存汇率",
  ],
  "Chưa tải được tỷ giá": ["Rate unavailable", "レート取得失敗", "환율 로드 실패", "汇率加载失败"],
  "Cập nhật": ["Refresh", "更新", "새로고침", "刷新"],
  "Dùng chữ cái đầu": ["Use initials", "頭文字を使用", "이니셜 사용", "使用首字母"],
  "Ngày giao dịch": ["Transaction date", "取引日", "거래일", "交易日期"],
};

class SettingsText {
  final String language;
  const SettingsText(this.language);
  String call(String vi) {
    final index = languages.keys.toList().indexOf(language);
    return index < 1
        ? (const {
                "Giải thích khóa thiết bị":
                    "Chỉ áp dụng khi đăng nhập bằng email và mật khẩu. Khi mở lại trang hoặc quay về từ nền, thiết bị sẽ yêu cầu Face ID, vân tay hoặc mã khóa màn hình. Sau khi đăng xuất, bạn cần đăng nhập bằng email hoặc Google.",
                "Quyền riêng tư sinh trắc học":
                    "Chỉ khóa giao diện trên trình duyệt này. Ứng dụng không nhận ảnh khuôn mặt hay mã PIN. Chỉ bật trên thiết bị cá nhân.",
                "Thiết bị chưa hỗ trợ":
                    "Chưa hỗ trợ. Hãy bật khóa màn hình và mở trang HTTPS bằng Safari hoặc Chrome.",
                "Xác minh để tiếp tục":
                    "Dùng Face ID, vân tay hoặc mã khóa thiết bị để tiếp tục.",
              }[vi] ??
              vi)
        : (_labels[vi] ?? appLabels[vi])?[index - 1] ?? vi;
  }

  String pick(String vi, String en, String ja, String ko, String zh) =>
      switch (language) {
        'en' => en,
        'ja' => ja,
        'ko' => ko,
        'zh' => zh,
        _ => vi,
      };
}

String trf(String key, List<Object?> args) => tr(key).replaceAllMapped(
  RegExp(r'\{(\d+)\}'),
  (m) => args[int.parse(m[1]!)].toString(),
);

extension CategoryLabel on CategoryModel {
  String get displayName {
    final n = int.tryParse(id);
    return n != null && n >= 1 && n <= 20 ? tr(name) : name;
  }
}

extension WalletLabel on WalletModel {
  String get walletLabel =>
      type == WalletType.cash && name == 'Tiền mặt' ? tr(name) : name;
}
