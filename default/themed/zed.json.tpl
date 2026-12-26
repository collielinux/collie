{
  "$schema": "https://zed.dev/schema/themes/v0.2.0.json",
  "name": "Collie",
  "author": "Collie, after Omazed by APS",
  "themes": [
    {
      "name": "Collie",
      "appearance": "{{ theme_type }}",
      "style": {
        "background.appearance": "opaque",
        "background": "{{ background }}",
        "foreground": "{{ foreground }}",
        "border": "{{ foreground }}1e",
        "border.variant": "{{ foreground }}14",
        "border.focused": "{{ accent }}",
        "border.selected": "{{ accent }}",
        "border.transparent": "#00000000",
        "border.disabled": "{{ foreground }}1e",
        "elevated_surface.background": "{{ dark_background }}",
        "surface.background": "{{ background }}",
        "drop_target.background": "{{ accent }}33",
        "element.background": "{{ background }}",
        "element.hover": "{{ lighter_background }}",
        "element.active": "{{ accent }}66",
        "element.selected": "{{ lighter_background }}",
        "element.disabled": "{{ mix background foreground 70% }}",
        "ghost_element.background": "#00000000",
        "ghost_element.hover": "{{ lighter_background }}",
        "ghost_element.active": "{{ accent }}66",
        "ghost_element.selected": "{{ accent }}33",
        "ghost_element.disabled": "{{ lighter_background }}",
        "text": "{{ foreground }}",
        "text.muted": "{{ mix background foreground 70% }}",
        "text.placeholder": "{{ mix background foreground 70% }}",
        "text.disabled": "{{ mix background foreground 70% }}",
        "text.accent": "{{ accent }}",
        "icon": "{{ foreground }}",
        "icon.muted": "{{ mix background foreground 70% }}",
        "icon.disabled": "{{ mix background foreground 70% }}",
        "icon.placeholder": "{{ mix background foreground 70% }}",
        "icon.accent": "{{ accent }}",
        "status_bar.background": "{{ dark_background }}",
        "title_bar.background": "{{ dark_background }}",
        "title_bar.inactive_background": "{{ dark_background }}",
        "toolbar.background": "{{ background }}",
        "tab_bar.background": "{{ dark_background }}",
        "tab.inactive_background": "{{ dark_background }}",
        "tab.active_background": "{{ background }}",
        "search.match_background": "{{ lighter_background }}",
        "panel.background": "{{ background }}",
        "panel.focused_border": "{{ accent }}",
        "pane.focused_border": "{{ accent }}",
        "pane_group.border": "{{ foreground }}1e",
        "scrollbar.thumb.background": "{{ foreground }}2d",
        "scrollbar.thumb.hover_background": "{{ foreground }}3f",
        "scrollbar.thumb.active_background": "{{ foreground }}59",
        "scrollbar.thumb.border": "#00000000",
        "scrollbar.track.background": "#00000000",
        "scrollbar.track.border": "#00000000",
        "minimap.thumb.background": "{{ foreground }}2d",
        "minimap.thumb.hover_background": "{{ foreground }}3f",
        "minimap.thumb.active_background": "{{ foreground }}59",
        "minimap.thumb.border": "#00000000",
        "editor.foreground": "{{ foreground }}",
        "editor.background": "{{ background }}",
        "editor.gutter.background": "{{ background }}",
        "editor.subheader.background": "{{ dark_background }}",
        "editor.active_line.background": "{{ lighter_background }}",
        "editor.highlighted_line.background": "{{ lighter_background }}",
        "editor.line_number": "{{ mix background foreground 70% }}",
        "editor.active_line_number": "{{ foreground }}",
        "editor.invisible": "{{ mix background foreground 70% }}",
        "editor.wrap_guide": "{{ lighter_background }}",
        "editor.active_wrap_guide": "{{ mix background foreground 70% }}",
        "editor.document_highlight.read_background": "{{ accent }}33",
        "editor.document_highlight.write_background": "{{ accent }}33",
        "terminal.background": "{{ background }}",
        "terminal.foreground": "{{ foreground }}",
        "terminal.bright_foreground": "{{ foreground }}",
        "terminal.dim_foreground": "{{ mix background foreground 70% }}",
        "terminal.ansi.black": "{{ background }}",
        "terminal.ansi.bright_black": "{{ muted }}",
        "terminal.ansi.dim_black": "{{ background }}",
        "terminal.ansi.red": "{{ red }}",
        "terminal.ansi.bright_red": "{{ bright_red }}",
        "terminal.ansi.dim_red": "{{ red }}",
        "terminal.ansi.green": "{{ green }}",
        "terminal.ansi.bright_green": "{{ bright_green }}",
        "terminal.ansi.dim_green": "{{ green }}",
        "terminal.ansi.yellow": "{{ yellow }}",
        "terminal.ansi.bright_yellow": "{{ bright_yellow }}",
        "terminal.ansi.dim_yellow": "{{ yellow }}",
        "terminal.ansi.blue": "{{ blue }}",
        "terminal.ansi.bright_blue": "{{ bright_blue }}",
        "terminal.ansi.dim_blue": "{{ blue }}",
        "terminal.ansi.magenta": "{{ magenta }}",
        "terminal.ansi.bright_magenta": "{{ bright_magenta }}",
        "terminal.ansi.dim_magenta": "{{ magenta }}",
        "terminal.ansi.cyan": "{{ cyan }}",
        "terminal.ansi.bright_cyan": "{{ bright_cyan }}",
        "terminal.ansi.dim_cyan": "{{ cyan }}",
        "terminal.ansi.white": "{{ foreground }}",
        "terminal.ansi.bright_white": "{{ bright_foreground }}",
        "terminal.ansi.dim_white": "{{ foreground }}",
        "link_text.hover": "{{ accent }}",
        "conflict": "{{ yellow }}",
        "conflict.background": "{{ yellow }}33",
        "conflict.border": "{{ yellow }}",
        "created": "{{ green }}",
        "created.background": "{{ green }}33",
        "created.border": "{{ green }}",
        "deleted": "{{ red }}",
        "deleted.background": "{{ red }}33",
        "deleted.border": "{{ red }}",
        "error": "{{ red }}",
        "error.background": "{{ red }}33",
        "error.border": "{{ red }}",
        "hidden": "{{ mix background foreground 70% }}",
        "hidden.background": "{{ background }}",
        "hidden.border": "{{ lighter_background }}",
        "hint": "{{ mix background foreground 70% }}",
        "hint.background": "{{ accent }}33",
        "hint.border": "{{ accent }}",
        "ignored": "{{ mix background foreground 70% }}",
        "ignored.background": "{{ background }}",
        "ignored.border": "{{ lighter_background }}",
        "info": "{{ accent }}",
        "info.background": "{{ accent }}33",
        "info.border": "{{ accent }}",
        "modified": "{{ yellow }}",
        "modified.background": "{{ yellow }}33",
        "modified.border": "{{ yellow }}",
        "predictive": "{{ mix background foreground 70% }}",
        "predictive.background": "{{ lighter_background }}",
        "predictive.border": "{{ lighter_background }}",
        "renamed": "{{ blue }}",
        "renamed.background": "{{ blue }}33",
        "renamed.border": "{{ blue }}",
        "success": "{{ green }}",
        "success.background": "{{ green }}33",
        "success.border": "{{ green }}",
        "unreachable": "{{ mix background foreground 70% }}",
        "unreachable.background": "{{ background }}",
        "unreachable.border": "{{ lighter_background }}",
        "warning": "{{ yellow }}",
        "warning.background": "{{ yellow }}66",
        "warning.border": "{{ yellow }}",
        "players": [
          {
            "cursor": "{{ accent }}",
            "background": "{{ accent }}",
            "selection": "{{ accent }}33"
          },
          {
            "cursor": "{{ magenta }}",
            "background": "{{ magenta }}",
            "selection": "{{ magenta }}33"
          },
          {
            "cursor": "{{ cyan }}",
            "background": "{{ cyan }}",
            "selection": "{{ cyan }}33"
          },
          {
            "cursor": "{{ green }}",
            "background": "{{ green }}",
            "selection": "{{ green }}33"
          }
        ],
        "version_control.added": "{{ green }}",
        "version_control.added_background": "{{ green }}33",
        "version_control.deleted": "{{ red }}",
        "version_control.deleted_background": "{{ red }}33",
        "version_control.modified": "{{ yellow }}",
        "version_control.modified_background": "{{ yellow }}33",
        "version_control.renamed": "{{ blue }}",
        "version_control.conflict": "{{ yellow }}",
        "version_control.ignored": "{{ mix background foreground 70% }}",
        "version_control.word_added": "{{ green }}66",
        "version_control.word_deleted": "{{ red }}66",
        "version_control.conflict_marker.ours": "{{ green }}33",
        "version_control.conflict_marker.theirs": "{{ blue }}33",
        "syntax": {
          "attribute": {
            "color": "{{ yellow }}"
          },
          "boolean": {
            "color": "{{ red }}"
          },
          "comment": {
            "color": "{{ mix background foreground 70% }}",
            "font_style": "italic"
          },
          "comment.doc": {
            "color": "{{ mix background foreground 70% }}",
            "font_style": "italic"
          },
          "constant": {
            "color": "{{ red }}"
          },
          "constructor": {
            "color": "{{ magenta }}"
          },
          "embedded": {
            "color": "{{ foreground }}"
          },
          "emphasis": {
            "color": "{{ red }}",
            "font_style": "italic"
          },
          "emphasis.strong": {
            "color": "{{ red }}",
            "font_weight": 700
          },
          "enum": {
            "color": "{{ cyan }}"
          },
          "function": {
            "color": "{{ blue }}"
          },
          "hint": {
            "color": "{{ cyan }}",
            "font_weight": 700
          },
          "keyword": {
            "color": "{{ magenta }}"
          },
          "label": {
            "color": "{{ blue }}"
          },
          "link_text": {
            "color": "{{ blue }}",
            "font_style": "italic"
          },
          "link_uri": {
            "color": "{{ magenta }}"
          },
          "number": {
            "color": "{{ red }}"
          },
          "operator": {
            "color": "{{ cyan }}"
          },
          "predictive": {
            "color": "{{ mix background foreground 70% }}",
            "font_style": "italic"
          },
          "preproc": {
            "color": "{{ foreground }}"
          },
          "primary": {
            "color": "{{ foreground }}"
          },
          "property": {
            "color": "{{ blue }}"
          },
          "punctuation": {
            "color": "{{ mix background foreground 70% }}"
          },
          "punctuation.bracket": {
            "color": "{{ mix background foreground 70% }}"
          },
          "punctuation.delimiter": {
            "color": "{{ mix background foreground 70% }}"
          },
          "punctuation.list_marker": {
            "color": "{{ mix background foreground 70% }}"
          },
          "punctuation.special": {
            "color": "{{ cyan }}"
          },
          "string": {
            "color": "{{ green }}"
          },
          "string.escape": {
            "color": "{{ magenta }}"
          },
          "string.regex": {
            "color": "{{ cyan }}"
          },
          "string.special": {
            "color": "{{ magenta }}"
          },
          "string.special.symbol": {
            "color": "{{ green }}"
          },
          "tag": {
            "color": "{{ blue }}"
          },
          "text.literal": {
            "color": "{{ green }}"
          },
          "title": {
            "color": "{{ blue }}",
            "font_weight": 700
          },
          "type": {
            "color": "{{ yellow }}"
          },
          "variable": {
            "color": "{{ foreground }}"
          },
          "variable.special": {
            "color": "{{ red }}"
          },
          "variant": {
            "color": "{{ blue }}"
          }
        }
      }
    }
  ]
}
