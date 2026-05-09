// Sample keyboard layouts for English, Bangla, and Banglish

import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';

/// Predefined keyboard layouts
class KeyboardLayouts {
  /// English QWERTY keyboard layout
  static KeyboardLayout englishQwerty() {
    return KeyboardLayout(
      id: 'layout_en_qwerty',
      language: 'en',
      languageName: 'English',
      rows: [
        // Row 1: Numbers and symbols
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'key_1',
            label: '1',
            secondaryLabel: '!',
            keyCode: '49',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_2',
            label: '2',
            secondaryLabel: '@',
            keyCode: '50',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_3',
            label: '3',
            secondaryLabel: '#',
            keyCode: '51',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_4',
            label: '4',
            secondaryLabel: '\$',
            keyCode: '52',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_5',
            label: '5',
            secondaryLabel: '%',
            keyCode: '53',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_6',
            label: '6',
            secondaryLabel: '^',
            keyCode: '54',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_7',
            label: '7',
            secondaryLabel: '&',
            keyCode: '55',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_8',
            label: '8',
            secondaryLabel: '*',
            keyCode: '56',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_9',
            label: '9',
            secondaryLabel: '(',
            keyCode: '57',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_0',
            label: '0',
            secondaryLabel: ')',
            keyCode: '48',
            keyType: KeyType.character,
          ),
        ]),

        // Row 2: QWERTYUIOP
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'key_q',
            label: 'Q',
            keyCode: '81',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_w',
            label: 'W',
            keyCode: '87',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_e',
            label: 'E',
            keyCode: '69',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_r',
            label: 'R',
            keyCode: '82',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_t',
            label: 'T',
            keyCode: '84',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_y',
            label: 'Y',
            keyCode: '89',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_u',
            label: 'U',
            keyCode: '85',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_i',
            label: 'I',
            keyCode: '73',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_o',
            label: 'O',
            keyCode: '79',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_p',
            label: 'P',
            keyCode: '80',
            keyType: KeyType.character,
          ),
        ]),

        // Row 3: ASDFGHJKL
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'key_a',
            label: 'A',
            keyCode: '65',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_s',
            label: 'S',
            keyCode: '83',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_d',
            label: 'D',
            keyCode: '68',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_f',
            label: 'F',
            keyCode: '70',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_g',
            label: 'G',
            keyCode: '71',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_h',
            label: 'H',
            keyCode: '72',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_j',
            label: 'J',
            keyCode: '74',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_k',
            label: 'K',
            keyCode: '75',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_l',
            label: 'L',
            keyCode: '76',
            keyType: KeyType.character,
          ),
        ]),

        // Row 4: ZXCVBNM
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'key_z',
            label: 'Z',
            keyCode: '90',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_x',
            label: 'X',
            keyCode: '88',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_c',
            label: 'C',
            keyCode: '67',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_v',
            label: 'V',
            keyCode: '86',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_b',
            label: 'B',
            keyCode: '66',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_n',
            label: 'N',
            keyCode: '78',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_m',
            label: 'M',
            keyCode: '77',
            keyType: KeyType.character,
          ),
        ]),

        // Row 5: Space and special keys
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'key_shift',
            label: '⇧ Shift',
            keyCode: '16',
            keyType: KeyType.modifier,
            description: 'Uppercase letters',
          ),
          KeyboardKey(
            id: 'key_space',
            label: 'Space',
            keyCode: '32',
            keyType: KeyType.space,
          ),
          KeyboardKey(
            id: 'key_backspace',
            label: '⌫ Back',
            keyCode: '8',
            keyType: KeyType.action,
            description: 'Delete last character',
          ),
          KeyboardKey(
            id: 'key_enter',
            label: '↵ Enter',
            keyCode: '13',
            keyType: KeyType.action,
            description: 'New line',
          ),
        ]),
      ],
      description: 'Standard QWERTY keyboard layout for English',
    );
  }

  /// Bangla keyboard layout (Ridmik style - simplified)
  static KeyboardLayout banglaRidmik() {
    return KeyboardLayout(
      id: 'layout_bn_ridmik',
      language: 'bn',
      languageName: 'Bangla',
      rows: [
        // Row 1 (consonants cluster)
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'bn_1',
            label: 'ৎ',
            keyCode: 'bn_1',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_2',
            label: 'ড়',
            keyCode: 'bn_2',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_3',
            label: 'ঢ',
            keyCode: 'bn_3',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_4',
            label: 'ণ',
            keyCode: 'bn_4',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_5',
            label: 'ত',
            keyCode: 'bn_5',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_6',
            label: 'র',
            keyCode: 'bn_6',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_7',
            label: 'ট',
            keyCode: 'bn_7',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_8',
            label: 'এ',
            keyCode: 'bn_8',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_9',
            label: 'ও',
            keyCode: 'bn_9',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_10',
            label: 'প',
            keyCode: 'bn_10',
            keyType: KeyType.character,
          ),
        ]),

        // Row 2
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'bn_q',
            label: 'া',
            keyCode: 'bn_q',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_w',
            label: 'স',
            keyCode: 'bn_w',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_e',
            label: 'ড',
            keyCode: 'bn_e',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_r',
            label: 'ত',
            keyCode: 'bn_r',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_t',
            label: 'গ',
            keyCode: 'bn_t',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_y',
            label: 'হ',
            keyCode: 'bn_y',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_u',
            label: 'জ',
            keyCode: 'bn_u',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_i',
            label: 'ক',
            keyCode: 'bn_i',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_o',
            label: 'ল',
            keyCode: 'bn_o',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_p',
            label: 'ং',
            keyCode: 'bn_p',
            keyType: KeyType.character,
          ),
        ]),

        // Row 3
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'bn_a',
            label: 'য',
            keyCode: 'bn_a',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_s',
            label: 'শ',
            keyCode: 'bn_s',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_d',
            label: 'চ',
            keyCode: 'bn_d',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_f',
            label: 'আ',
            keyCode: 'bn_f',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_g',
            label: 'ব',
            keyCode: 'bn_g',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_h',
            label: 'ন',
            keyCode: 'bn_h',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_j',
            label: 'ম',
            keyCode: 'bn_j',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_k',
            label: 'ঋ',
            keyCode: 'bn_k',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_l',
            label: 'ল্',
            keyCode: 'bn_l',
            keyType: KeyType.character,
          ),
        ]),

        // Row 4 - space and actions
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'bn_shift',
            label: '⇧ Shift',
            keyCode: 'bn_shift',
            keyType: KeyType.modifier,
          ),
          KeyboardKey(
            id: 'bn_space',
            label: 'Space',
            keyCode: 'bn_space',
            keyType: KeyType.space,
          ),
          KeyboardKey(
            id: 'bn_comma',
            label: ',',
            keyCode: 'bn_comma',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'bn_backspace',
            label: '⌫ Back',
            keyCode: 'bn_backspace',
            keyType: KeyType.action,
          ),
          KeyboardKey(
            id: 'bn_enter',
            label: '↵ Enter',
            keyCode: 'bn_enter',
            keyType: KeyType.action,
          ),
        ]),
      ],
      description: 'Bangla Ridmik-style layout (mobile-friendly)',
    );
  }

  /// Banglish (phonetic) keyboard layout
  static KeyboardLayout banglishPhonetic() {
    return KeyboardLayout(
      id: 'layout_bn_phonetic',
      language: 'bn-phonetic',
      languageName: 'Banglish (Phonetic)',
      rows: [
        KeyboardRow(keys: [
          KeyboardKey(
            id: 'key_bl_a',
            label: 'a',
            keyCode: '65',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_bl_i',
            label: 'i',
            keyCode: '73',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_bl_u',
            label: 'u',
            keyCode: '85',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_bl_e',
            label: 'e',
            keyCode: '69',
            keyType: KeyType.character,
          ),
          KeyboardKey(
            id: 'key_bl_o',
            label: 'o',
            keyCode: '79',
            keyType: KeyType.character,
          ),
        ]),
      ],
      description: 'Phonetic Banglish (a, i, u, e, o for Bangla vowels)',
    );
  }
}
