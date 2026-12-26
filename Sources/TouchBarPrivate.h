// API privat AppKit untuk menampilkan Touch Bar "system modal"
// (teknik yang sama dipakai MTMR / Pock). Fungsi C dari DFRFoundation
// dimuat lewat dlopen di TouchBarController.swift, jadi tidak perlu link.
#import <AppKit/AppKit.h>

@interface NSTouchBarItem (JagaPrivate)
+ (void)addSystemTrayItem:(NSTouchBarItem * _Nonnull)item;
+ (void)removeSystemTrayItem:(NSTouchBarItem * _Nonnull)item;
@end

@interface NSTouchBar (JagaPrivate)
+ (void)presentSystemModalTouchBar:(NSTouchBar * _Nonnull)touchBar
                         placement:(long long)placement
          systemTrayItemIdentifier:(NSTouchBarItemIdentifier _Nullable)identifier;
+ (void)dismissSystemModalTouchBar:(NSTouchBar * _Nonnull)touchBar;
+ (void)minimizeSystemModalTouchBar:(NSTouchBar * _Nonnull)touchBar;
@end

// Mesin audio Apple melempar NSException (bukan error Swift) kalau format mikrofon berubah mendadak,
// misalnya saat ada panggilan suara. Tanpa penangkap ini aplikasi langsung tertutup.
static inline NSString * _Nullable JagaCoba(void (NS_NOESCAPE ^ _Nonnull kerja)(void)) {
    @try { kerja(); return nil; }
    @catch (NSException *e) { return [NSString stringWithFormat:@"%@: %@", e.name, e.reason]; }
}
