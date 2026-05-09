# Voice command recognition and processing

import logging
import re
from typing import Optional, Dict, List
from enum import Enum

logger = logging.getLogger(__name__)

class CommandType(str, Enum):
    """Types of voice commands"""
    DELETE_WORD = "delete_word"
    DELETE_CHAR = "delete_char"
    NEW_LINE = "new_line"
    TAB = "tab"
    SPACE = "space"
    CLEAR = "clear"
    SEND = "send"
    COPY = "copy"
    PASTE = "paste"
    UNDO = "undo"
    REDO = "redo"
    PUNCTUATION = "punctuation"
    NAVIGATION = "navigation"
    UNKNOWN = "unknown"

class VoiceCommandProcessor:
    """Process and recognize voice commands"""
    
    # Command patterns
    COMMAND_PATTERNS = {
        CommandType.DELETE_WORD: [
            r'delete\s+(?:last\s+)?word',
            r'remove\s+(?:last\s+)?word',
            r'erase\s+(?:last\s+)?word',
        ],
        CommandType.DELETE_CHAR: [
            r'delete\s+(?:last\s+)?(?:character|char)',
            r'backspace',
            r'delete',
        ],
        CommandType.NEW_LINE: [
            r'new\s+line',
            r'next\s+line',
            r'enter',
            r'return',
        ],
        CommandType.TAB: [
            r'tab',
            r'indent',
        ],
        CommandType.SPACE: [
            r'space',
        ],
        CommandType.CLEAR: [
            r'clear\s+(?:all|text|screen)',
            r'clear',
        ],
        CommandType.SEND: [
            r'send\s+(?:message|text)',
            r'send',
            r'submit',
        ],
        CommandType.COPY: [
            r'copy',
        ],
        CommandType.PASTE: [
            r'paste',
        ],
        CommandType.UNDO: [
            r'undo',
        ],
        CommandType.REDO: [
            r'redo',
        ],
    }
    
    # Punctuation patterns
    PUNCTUATION_PATTERNS = {
        '.': r'(?:period|dot|full\s+stop)',
        ',': r'(?:comma)',
        '!': r'(?:exclamation|exclamation\s+mark)',
        '?': r'(?:question\s+mark|question)',
        ';': r'(?:semicolon)',
        ':': r'(?:colon)',
        '"': r'(?:quote|double\s+quote)',
        "'": r"(?:apostrophe|single\s+quote)",
        '(': r'(?:open\s+(?:paren|parenthesis))',
        ')': r'(?:close\s+(?:paren|parenthesis))',
        '[': r'(?:open\s+bracket)',
        ']': r'(?:close\s+bracket)',
        '{': r'(?:open\s+brace)',
        '}': r'(?:close\s+brace)',
        '-': r'(?:dash|hyphen)',
        '/': r'(?:slash|forward\s+slash)',
        '\\': r'(?:backslash)',
    }
    
    @staticmethod
    def process_command(text: str) -> Dict[str, any]:
        """
        Process and recognize command from text
        
        Args:
            text: Recognized speech text
        
        Returns:
            dict: Command information
        """
        text_lower = text.lower().strip()
        
        # Check for special punctuation commands
        for punct, pattern in VoiceCommandProcessor.PUNCTUATION_PATTERNS.items():
            if re.search(pattern, text_lower):
                return {
                    'type': CommandType.PUNCTUATION.value,
                    'command': 'punctuation',
                    'character': punct,
                    'text': punct,
                    'confidence': 0.95,
                }
        
        # Check for other commands
        for cmd_type, patterns in VoiceCommandProcessor.COMMAND_PATTERNS.items():
            for pattern in patterns:
                if re.search(pattern, text_lower):
                    return {
                        'type': cmd_type.value,
                        'command': cmd_type.value,
                        'text': None,
                        'confidence': 0.90,
                    }
        
        # Not a command - return as dictation
        return {
            'type': CommandType.UNKNOWN.value,
            'command': 'dictation',
            'text': text,
            'confidence': 0.85,
        }
    
    @staticmethod
    def extract_command_and_dictation(text: str) -> tuple:
        """
        Extract command and dictation from mixed text
        
        Args:
            text: Mixed command and dictation text
        
        Returns:
            tuple: (command_info, remaining_text)
        """
        result = VoiceCommandProcessor.process_command(text)
        
        if result['type'] != CommandType.UNKNOWN.value:
            # This is a command, no dictation text
            return (result, None)
        else:
            # This is dictation
            return (None, text)
    
    @staticmethod
    def get_supported_commands() -> List[str]:
        """Get list of supported commands"""
        return [cmd.value for cmd in CommandType if cmd != CommandType.UNKNOWN]

# Singleton instance
voice_command_processor = VoiceCommandProcessor()
