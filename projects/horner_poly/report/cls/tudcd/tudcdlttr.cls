%%
%% This is file `tudcdlttr.cls',
%% generated with the docstrip utility.
%%
%% The original source files were:
%%
%% tudcd-common.dtx  (with options: `identification,class,pre')
%% tudcd-letter.dtx  (with options: `identification,letter')
%% tudcd-fonts.dtx  (with options: `prelim-declaration,letter')
%% tudcd-colors.dtx  (with options: `prelim-declaration,letter')
%% tudcd-common.dtx  (with options: `identification,class,post')
%% tudcd-common.dtx  (with options: `prelim-declaration,class')
%% tudcd-common.dtx  (with options: `option,pre,class')
%% tudcd-common.dtx  (with options: `option,peri,class')
%% tudcd-letter.dtx  (with options: `option,peri,letter')
%% tudcd-fonts.dtx  (with options: `option-useserif,peri,letter')
%% tudcd-fonts.dtx  (with options: `option-fontsize,peri,letter')
%% tudcd-colors.dtx  (with options: `option,peri,letter')
%% tudcd-common.dtx  (with options: `option,post,class')
%% tudcd-common.dtx  (with options: `optionloading,pre,class')
%% tudcd-common.dtx  (with options: `optionloading,peri,class')
%% tudcd-common.dtx  (with options: `optionloading,post,class')
%% tudcd-common.dtx  (with options: `header,peri,class')
%% tudcd-fonts.dtx  (with options: `header,peri,letter')
%% tudcd-colors.dtx  (with options: `header,peri,letter')
%% tudcd-common.dtx  (with options: `baseclassloading,pre,class')
%% tudcd-letter.dtx  (with options: `baseclassloading,peri,letter')
%% tudcd-common.dtx  (with options: `baseclassloading,post,class')
%% tudcd-common.dtx  (with options: `body,pre,class')
%% tudcd-fonts.dtx  (with options: `body,peri,letter')
%% tudcd-letter.dtx  (with options: `body,peri,letter')
%% tudcd-common.dtx  (with options: `body,post,class')
%% 
%% This is a generated file.
%% 
%% Copyright (C) 2025 Jochen Diepelt
%% 
%% This file may be distributed and/or modified under the
%% conditions of the LaTeX Project Public License, either
%% version 1.3 of this license or (at your option) any later
%% version. The latest version of this license is in:
%% 
%% http://www.latex-project.org/lppl.txt
%% 
%% and version 1.3c or later is part of all distributions of
%% LaTeX version 2025-05-04 or later.
%% 
%% START IDENTIFICATION
\NeedsTeXFormat{LaTeX2e}[2023/08/03]
\RequirePackage{expl3}
\newcommand\tudcd@common@version{0.7.1}
\newcommand\tudcd@common@date{2026/04/22}
\ProvidesExplClass{tudcdlttr}{\tudcd@common@date}{\tudcd@common@version}{Briefe im Corporate Design der Technischen Universität Dresden}
%% Option addfield hat nun keinen Effekt mehr, da \@addrfield umdefiniert worden ist.
%% Genausowenig hat Option backaddr keinen Effekt mehr.
%% specialmail ist auch rausgeflogen aus den funktionierenden KOMAVars
\bool_new:N\l__tudcd_use_seriffont_bool
\dim_const:Nn\c__tudcd_typo_point_dim{73015sp}
\newlength\tudpt%
\setlength\tudpt{\c__tudcd_typo_point_dim}
\tl_new:N\l__tudcd_background_color_tl
\tl_new:N\l__tudcd_second_background_color_tl
\tl_new:N\l__tudcd_highlight_color_tl
\cs_if_exist:NF\color_select:V{
  \cs_generate_variant:Nn\color_select:n{ V }
}
\cs_new:Nn \__tudcd_select_highlight_color:
{
  \tl_if_empty:NF\l__tudcd_highlight_color_tl{\color_select:V\l__tudcd_highlight_color_tl}
}
\cs_new:Nn \__tudcd_select_background_color:
{
  \tl_if_empty:NF\l__tudcd_background_color_tl{\color_select:V\l__tudcd_background_color_tl}
}
\cs_new:Nn \__tudcd_select_second_background_color:
{
  \tl_if_empty:NF\l__tudcd_second_background_color_tl{\color_select:V\l__tudcd_second_background_color_tl}
}
\NewDocumentCommand\SelectTUDCDHighlightColor{}{
  \__tudcd_select_highlight_color:
}
\NewDocumentCommand\SelectTUDCDSecondaryColor{}{
  \__tudcd_select_background_color:
}
\NewDocumentCommand\SelectTUDCDTertiaryColor{}{
  \__tudcd_select_second_background_color:
}
\ProvideDocumentCommand\TUDCDoptions{m}{
  \keys_set:nn{ tudcd }{ #1 }
}
\ProvideDocumentCommand\TUDCDsetup{m}{
  \keys_set:nn{ tudcd }{ #1 }
}
\clist_gclear_new:N \g__tudcd_prohibited_clist%
\cs_new:Nn \__tudcd_add_to_prohibited_options:n
{
  \clist_gput_right:Nn\g__tudcd_prohibited_clist{#1}
}
\hook_new:n{tudcd@prohibitedkey}
\msg_new:nnnn{ tudcd }{ options/prohibitedkeyerror }{
  You~have~used~key~'#1',~which~must~not~be~set~in~TUD~Script! }{
  If~you~wish~to~use~'#1'~alongside~tudcdscr,~please~set~the~'unrestricted'~option~as~a~global~document~option.~
  However,~any~guarantees~made~with~tudcdscr~may~not~apply~when~using~the~'unrestricted'~option. \\ \\
  If~you~think~this~option~should~be~part~of~tudcdscr,~please~open~an~issue~at~<https://github.com/tud-cd/tudcd-scr/issues>
}
\msg_new:nnn{ tudcd }{ options/unrestrictedmodeinfo }{ You~have~set~option~'#1',~prohibited~keys~are~now~allowed. }
\str_new:N \l__tudcd_logolang_str
\str_new:N \l__tudcd_logomodel_str
\str_new:N \l__tudcd_logocolor_str
%% START OPTIONS
\keys_define:nn { tudcd }{
  unrestricted .code:n = {
    \msg_info:nnn{ tudcd }{ options/unrestrictedmodeinfo }{ unrestricted }
    \msg_set:nnnn { tudcd } { options/prohibitedkeyerror } { In~unrestricted~mode,~prohibited~key~'##1'~gets~set.} {}
    \msg_redirect_name:nnn{ tudcd }{ options/prohibitedkeyerror }{ info }
  },
  unrestricted .value_forbidden:n = true,
  unrestricted .usage:n = load,
  logo .code:n =
  {
    \keys_set:nn { tudcd / logo }{ #1 }
  },
  logo/language .choices:nn =
  { de, en, auto }
  { \str_if_eq:nVTF { auto } { \l_keys_choice_tl } {
      \hook_gput_code:nnn{package/babel/after}{tudcd-language-detection-babel}{
        \str_set:Ne \l__tudcd_logolang_str { \BCPdata{main.language} }
      }
      \hook_gput_code:nnn{package/polyglossia/after}{tudcd-language-detection-polyglossia}{
        \str_set:Ne \l__tudcd_logolang_str { \BCPdata{main.language} }
      }
    }{
       \str_set_eq:NN \l__tudcd_logolang_str \l_keys_choice_tl
    }
  },
  logo/language .initial:n = { de },
  logo/colormodel .choices:nn =
  { cmyk, rgb }
  {
    \str_set_eq:NN \l__tudcd_logomodel_str \l_keys_choice_tl
  },
  logo/colormodel .initial:n = { rgb },
  logo/color .choices:nn =
  { blue, white, black }
  {
    \str_set_eq:NN \l__tudcd_logocolor_str \l_keys_choice_tl
  },
  logo/color .initial:n = { blue },
%% Option addfield hat nun keinen Effekt mehr, da \@addrfield umdefiniert worden ist.
%% Genausowenig hat Option backaddr keinen Effekt mehr.
%% specialmail ist auch rausgeflogen aus den funktionierenden KOMAVars
  useseriffont .bool_set:N = \l__tudcd_use_seriffont_bool,
  useseriffont .usage:n = preamble,
  useseriffont .default:n = true,
  useseriffont .initial:n = false,
  color .code:n = {
    \keys_set:nn{ tudcd / color }{ #1 }
  },
  color/highlight-color .tl_set:N = \l__tudcd_highlight_color_tl,
  color/highlight-color .initial:n = {Brilliantblau},
  color/secondary-color .tl_set:N = \l__tudcd_background_color_tl,
  color/secondary-color .initial:n = {Weiss},
  color/tertiary-color .tl_set:N = \l__tudcd_second_background_color_tl,
  color/tertiary-color .initial:n = {.},
  color/model .choices:nn = {
    rgb, cmyk
  }{
    \str_case:VnF\l_keys_choice_tl{
      {rgb}{
        \tl_set:Nn\l_color_fixed_model_tl{rgb}
      }
      {cmyk}{
        \tl_set:Nn\l_color_fixed_model_tl{cmyk}
      }
    }{
    }
  },
  color/model .initial:n = rgb,
}
%% START OPTIONLOADING
\clist_map_inline:Nn\g__tudcd_prohibited_clist {
  \keys_define:nn{ tudcd }{
    #1 .code:n = {
      \hook_gput_code:nnn{tudcd@prohibitedkey}{#1 keyerror}{
        \msg_error:nnn{ tudcd }{ options/prohibitedkeyerror }{ #1 }
      }
    }
  }
}
\ProcessKeyOptions[tudcd]
\msg_new:nnnn{ tudcd }{ options/globalkeyerror }{ You~have~used~key~'#1',~which~can~only~be~set~as~a~class~option! }{
  The~key~'#1'~must~be~set~in~\iow_char:N\\ documentclass[ ... ]\{scrarticle\}.
}
\prop_map_inline:Nn \l_keys_usage_load_prop {
  \clist_map_inline:nn { #2 } {
    \keys_define:nn { #1 } { ##1 .undefine: }% Entfernen des Keys
    \keys_define:nn { #1 } { ##1 .code:n = {
      \msg_error:nnn{ tudcd }{ options/globalkeyerror }{ ##1 }
      }
    }
  }
}
\msg_new:nnnn{ tudcd }{ options/latekeyerror }{ You~have~used~key~'#1',~which~can~only~be~set~inside~the~preamble! }{
  The~key~'#1'~must~be~set~in~\iow_char:N\\ TUDCDsetup\{ ... \}.
}
\hook_gput_code:nnn{ begindocument/before }{ tudcd/lateoptioninvalidation }{
  \prop_map_inline:Nn \l_keys_usage_preamble_prop {
    \clist_map_inline:nn { #2 } {
      \keys_define:nn { #1 } { ##1 .undefine: }% Entfernen des Keys
      \keys_define:nn { #1 } { ##1 .code:n = {
        \msg_error:nnn{ tudcd }{ options/latekeyerror }{ ##1 }
        }
      }
    }
  }
}
\hook_use:n{tudcd@prohibitedkey}
%%
\RequirePackage{graphicx}

\msg_new:nnn{ tudcd }{ logoconfig/logolanguagerror }{ Illegal~string~'#1'~for~logolanguage!~This~error~should~not~appear,~please~report~an~issue~to~<https://github.com/tud-cd/tudcd-scr/issues>. }
\msg_new:nnn{ tudcd }{ logoconfig/logomodelerror }{ Illegal~string~'#1'~for~logo~color~model!~This~error~should~not~appear,~please~report~an~issue~to~<https://github.com/tud-cd/tudcd-scr/issues>. }
\msg_new:nnn{ tudcd }{ logoconfig/logocolorerror }{ Illegal~string~'#1'~for~logo~color!~This~error~should~not~appear,~please~report~an~issue~to~<https://github.com/tud-cd/tudcd-scr/issues>. }
%%
\cs_new:Nn \__tudcd_typeset_logo:n
{
  \str_case:VnF\l__tudcd_logocolor_str{
  { blue  }{
    \str_case:VnF\l__tudcd_logolang_str{
      {de}{
        \str_case:VnF\l__tudcd_logomodel_str{
          {cmyk}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_CMYK_horizontal_blau_de}}}%
          }
          {rgb}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_RGB_horizontal_blau_de}}}%
          }
        }{% False Branch
\msg_critical:nnV{tudcd}{logoconfig/logomodelerror}\l__tudcd_logomodel_str
        }
      }
      {en}{
        \str_case:VnF\l__tudcd_logomodel_str{
          {cmyk}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_CMYK_horizontal_blau_en}}}%
          }
          {rgb}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_RGB_horizontal_blau_en}}}%
          }
        }{% False Branch
\msg_critical:nnV{tudcd}{logoconfig/logomodelerror}\l__tudcd_logomodel_str
        }
      }
    }{
\msg_critical:nnV{tudcd}{logoconfig/logolanguagerror}\l__tudcd_logolang_str
    }
  }% BLUE ende
  { white }{
    \str_case:VnF\l__tudcd_logolang_str{
      {de}{
        \str_case:VnF\l__tudcd_logomodel_str{
          {cmyk}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_CMYK_horizontal_weiss_de}}}%
          }
          {rgb}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_RGB_horizontal_weiss_de}}}%
          }
        }{% False Branch
\msg_critical:nnV{tudcd}{logoconfig/logomodelerror}\l__tudcd_logomodel_str
        }
      }
      {en}{
        \str_case:VnF\l__tudcd_logomodel_str{
          {cmyk}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_CMYK_horizontal_weiss_en}}}%
          }
          {rgb}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_RGB_horizontal_weiss_en}}}%
          }
        }{% False Branch
\msg_critical:nnV{tudcd}{logoconfig/logomodelerror}\l__tudcd_logomodel_str
        }
      }
    }{
\msg_critical:nnV{tudcd}{logoconfig/logolanguagerror}\l__tudcd_logolang_str
    }
  }% Weiss ende
  { black }{
    \str_case:VnF\l__tudcd_logolang_str{
      {de}{
        \str_case:VnF\l__tudcd_logomodel_str{
          {cmyk}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_CMYK_horizontal_schwarz_de}}}%
          }
          {rgb}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_RGB_horizontal_schwarz_de}}}%
          }
        }{% False Branch
\msg_critical:nnV{tudcd}{logoconfig/logomodelerror}\l__tudcd_logomodel_str
        }
      }
      {en}{
        \str_case:VnF\l__tudcd_logomodel_str{
          {cmyk}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_CMYK_horizontal_schwarz_en}}}%
          }
          {rgb}{
\resizebox*{!}{#1}{\raisebox{-1.65mm}[20.0mm][2.0mm]{\includegraphics{logo/TUD-Logo_RGB_horizontal_schwarz_en}}}%
          }
        }{% False Branch
\msg_critical:nnV{tudcd}{logoconfig/logomodelerror}\l__tudcd_logomodel_str
        }
      }
    }{
\msg_critical:nnV{tudcd}{logoconfig/logolanguagerror}\l__tudcd_logolang_str
    }
  }
  }{
\msg_critical:nnV{tudcd}{logoconfig/logocolorerror}\l__tudcd_logocolor_str
  }
}
\NewDocumentCommand\TypesetTUDLogo{o m}{
  \group_begin:
  \IfValueT{#1}{
    \keys_set:nn{ tudcd/logo }{ #1 }
  }
  \__tudcd_typeset_logo:n{#2}
  \group_end:
}
\RequirePackage{xcolor}
\cs_new:Nn \__tudcd_definecolor:nnn
{
  \color_set:nnn{#1}{#2}{#3}
  \definecolor{#1}{#2}{#3}%
}
%% Primärfarben
\__tudcd_definecolor:nnn{Brilliantblau}{RGB/cmyk}{0,0,140/1,0.80,0.05,0}%
\__tudcd_definecolor:nnn{Dunkelblau}{RGB/cmyk}{0,20,80/1,0.70,0.10,0.60}%
%% Sekundärfarben
\__tudcd_definecolor:nnn{Blau1}{RGB/cmyk}{47,87,178/0.90,0.50,0,0}%
\__tudcd_definecolor:nnn{Blau2}{RGB/cmyk}{151,198,255/0.43,0.15,0,0}%
\__tudcd_definecolor:nnn{Violett1}{RGB/cmyk}{115,105,190/0.64,0.62,0,0}%
\__tudcd_definecolor:nnn{Violett2}{RGB/cmyk}{200,200,255/0.20,0.20,0,0}%
\__tudcd_definecolor:nnn{Magenta1}{RGB/cmyk}{188,21,137/0.30,0.96,0,0}%
\__tudcd_definecolor:nnn{Magenta2}{RGB/cmyk}{255,185,255/0.0,0.30,0.0,0.0}%
\__tudcd_definecolor:nnn{Rot1}{RGB/cmyk}{210,15,65/0,1,0.60,0}%
\__tudcd_definecolor:nnn{Rot2}{RGB/cmyk}{255,170,165/0,0.44,0.27,0}%
\__tudcd_definecolor:nnn{Orange1}{RGB/cmyk}{200,80,0/0,0.90,1,0.20}%
\__tudcd_definecolor:nnn{Orange2}{RGB/cmyk}{255,190,120/0,0.30,0.55,0}%
\__tudcd_definecolor:nnn{Gelb1}{RGB/cmyk}{255,199,0/0,0.25,1,0}%
\__tudcd_definecolor:nnn{Gelb2}{RGB/cmyk}{255,228,131/0,0.05,0.50,0}%
\__tudcd_definecolor:nnn{Oliv1}{RGB/cmyk}{118,122,35/0.50,0.35,1,0.22}%
\__tudcd_definecolor:nnn{Oliv2}{RGB/cmyk}{210,220,70/0.25,0,0.81,0}%
\__tudcd_definecolor:nnn{Gruen1}{RGB/cmyk}{0,125,75/0.90,0,0.80,0.15}%
\__tudcd_definecolor:nnn{Gruen2}{RGB/cmyk}{140,230,170/0.45,0,0.45,0}%
\__tudcd_definecolor:nnn{Tuerkis1}{RGB/cmyk}{10,119,127/1,0.10,0.30,0.40}%
\__tudcd_definecolor:nnn{Tuerkis2}{RGB/cmyk}{140,230,215/0.45,0.0,0.20,0.0}%
%% Nichtfarbige
\__tudcd_definecolor:nnn{Schwarz}{RGB/cmyk}{0,0,0/0,0,0,1}%
\__tudcd_definecolor:nnn{Weiss}{RGB/cmyk}{255,255,255/0,0,0,0}%
\__tudcd_definecolor:nnn{Grau100}{RGB/cmyk}{50,63,75/45,20,5,80}%
\__tudcd_definecolor:nnn{Grau80}{RGB/cmyk}{86,99,113/36,16,4,64}%
\__tudcd_definecolor:nnn{Grau60}{RGB/cmyk}{125,136,148/27,12,3,48}%
\__tudcd_definecolor:nnn{Grau40}{RGB/cmyk}{165,174,184/18,8,2,32}%
\__tudcd_definecolor:nnn{Grau20}{RGB/cmyk}{208,213,220/9,4,1,16}%
\__tudcd_definecolor:nnn{Grau10}{RGB/cmyk}{231,233,237/5,2,1,8}%

\colorlet{highlightcolor}{\tl_use:N\l__tudcd_highlight_color_tl}
\colorlet{secondarycolor}{\tl_use:N\l__tudcd_background_color_tl}
\colorlet{tertiarycolor} {\tl_use:N\l__tudcd_second_background_color_tl}
\keys_define:nn { tudcd }{
  color/highlight-color .code:n = {
    \tl_set:Nn\l__tudcd_highlight_color_tl{#1}
    \colorlet{highlightcolor}{#1}
  },
  color/secondary-color .code:n = {
    \tl_set:Nn\l__tudcd_background_color_tl{#1}
    \colorlet{secondarycolor}{#1}
  },
  color/tertiary-color  .code:n = {
    \tl_set:Nn\l__tudcd_second_background_color_tl{#1}
    \colorlet{tertiarycolor}{#1}
  }
}
%% START BASECLASSLOADING
\LoadClass{scrlttr2}%
%% Option addfield hat nun keinen Effekt mehr, da \@addrfield umdefiniert worden ist.
%% Genausowenig hat Option backaddr keinen Effekt mehr.
%% specialmail ist auch rausgeflogen aus den funktionierenden KOMAVars
%% START BODY
\bool_if:nF{\l__tudcd_use_seriffont_bool}{
  % Falls nicht die Serifenschrift verwendet werden soll, wird der Default auf die Serifenlose gesetzt.
  \PassOptionsToPackage{sfdefault}{notomath}
  \renewcommand*{\familydefault}{\sfdefault}
}
\PassOptionsToPackage{semibold,medium}{noto-sans}
\PassOptionsToPackage{semibold,medium}{noto-serif}
\RequirePackage{notomath}
\bool_new:N\l__tudcd_if_engine_opentype_bool

\cs_if_exist_use:NTF\sys_if_engine_opentype:TF{
  {\bool_set_true:N\l__tudcd_if_engine_opentype_bool}
  {\bool_set_false:N\l__tudcd_if_engine_opentype_bool}
}{
\RequirePackage{iftex}
\legacy_if:nTF{tutex}
  {\bool_set_true:N\l__tudcd_if_engine_opentype_bool}
  {\bool_set_false:N\l__tudcd_if_engine_opentype_bool}
}

\bool_if:nTF{\l__tudcd_if_engine_opentype_bool}{
\RequirePackage{fontspec}
  % Hier wird LuaTeX oder XeTeX verwendet
\setmonofont{NotoSansMono}[
  UprightFont=*-Medium,
  BoldFont=*-SemiBold,
  FontFace={ul}{n}{*-Thin},
  FontFace={el}{n}{*-ExtraLight},
  FontFace={l}{n}{*-Light},
  FontFace={sb}{n}{*-SemiBold},
  FontFace={b}{n}{*-Bold},
  FontFace={eb}{n}{*-ExtraBold},
  FontFace={ub}{n}{*-Black},
  FontFace = {medium}{n}{*-Medium},
  FontFace = {sb}{n}{*-SemiBold}
]
\defaultfontfeatures{
  UprightFont=*-Medium,
  ItalicFont=*-MediumItalic,
  BoldFont=*-SemiBold,
  BoldItalicFont=*-SemiBoldItalic,
  FontFace={ul}{n}{*-Thin},
  FontFace={ul}{it}{*-ThinItalic},
  FontFace={el}{n}{*-ExtraLight},
  FontFace={el}{it}{*-ExtraLightItalic},
  FontFace={l}{n}{*-Light},
  FontFace={l}{it}{*-LightItalic},
  FontFace={sb}{n}{*-SemiBold},
  FontFace={sb}{it}{*-SemiBoldItalic},
  FontFace={b}{n}{*-Bold},
  FontFace={b}{it}{*-BoldItalic},
  FontFace={eb}{n}{*-ExtraBold},
  FontFace={eb}{it}{*-ExtraBoldItalic},
  FontFace={ub}{n}{*-Black},
  FontFace={ub}{it}{*-BlackItalic},
  FontFace = {medium}{n}{*-Medium},
  FontFace = {medium}{it}{*-MediumItalic},
}
\setmainfont{NotoSerif}
\setsansfont{NotoSans}
}{ % Hier ist pdfTeX verwendet worden.
\renewcommand*{\bfdefault}{sb}
\renewcommand*{\mddefault}{medium}
}
\DeclareRobustCommand{\cdulseries}{\fontseries{ul}\selectfont}
\DeclareTextFontCommand{\textcdul}{\cdulseries}
\DeclareRobustCommand{\cdelseries}{\fontseries{el}\selectfont}
\DeclareTextFontCommand{\textcdel}{\cdelseries}
\DeclareRobustCommand{\cdlseries}{\fontseries{l}\selectfont}
\DeclareTextFontCommand{\textcdl}{\cdlseries}
\DeclareRobustCommand{\cdslseries}{\fontseries{m}\selectfont}
\DeclareTextFontCommand{\textcdsl}{\cdslseries}
\DeclareRobustCommand{\cdmseries}{\fontseries{medium}\selectfont}
\DeclareTextFontCommand{\textcdm}{\cdmseries}
\DeclareRobustCommand{\cdsbseries}{\fontseries{sb}\selectfont}
\DeclareTextFontCommand{\textcdsb}{\cdsbseries}
\DeclareRobustCommand{\cdbseries}{\fontseries{b}\selectfont}
\DeclareTextFontCommand{\textcdb}{\cdbseries}
\DeclareRobustCommand{\cdebseries}{\fontseries{eb}\selectfont}
\DeclareTextFontCommand{\textcdeb}{\cdebseries}
\DeclareRobustCommand{\cdubseries}{\fontseries{ub}\selectfont}
\DeclareTextFontCommand{\textcdub}{\cdubseries}

\newkomavar{tudprincipalline}
\setkomavar{tudprincipalline}{}
%% Kopfzeile
\setkomavar{firsthead}{\__tudcd_typeset_logo:n{18.6mm} \hfill \parbox{43mm}{
\color{Brilliantblau}
\fontsize{7\tudpt}{9\tudpt}\selectfont \usekomavar{tudprincipalline}}}
\setplength{firstheadhpos}{25mm}
\setplength{firstheadvpos}{18mm}
\setplength{firstheadwidth}{178mm}

\setkomafont{lettertitle}{\fontsize{12\tudpt}{14\tudpt}\selectfont\cdmseries}
\setkomafont{lettersubject}{\fontsize{10\tudpt}{12\tudpt}\selectfont\cdmseries }
\renewcommand{\normalsize}{\fontsize{10\tudpt}{12\tudpt}\selectfont}
\setlength{\parindent}{0pt}
%% Addressfenster
%% Und alles was dazugehört
\setkomafont{addressee}{\fontsize{10\tudpt}{13\tudpt}\selectfont}
\setplength{toaddrhpos}{25mm}
\setplength{toaddrvpos}{52mm-7\tudpt}
\setplength{toaddrwidth}{80mm}
\setplength{toaddrheight}{38mm+7\tudpt}
\setplength{backaddrheight}{7\tudpt}
\KOMAoption{fromrule}{false}
\KOMAoption{backaddress}{plain}
\KOMAoption{addrfield}{topaligned}
%%
\setkomafont{backaddress}{\fontsize{7\tudpt}{9\tudpt}\selectfont\color{Brilliantblau}}
\setkomavar{backaddress}{}
%% move@topt -> move to page top
%% move@frompt -> move from page top
%% move@topl -> move to page left
\coffin_new:N\l__tudcd_addressfield_coffin %% Coffin für alles addressfeldmäßige
\coffin_new:N\l__tudcd_backaddress_coffin
\coffin_new:N\l__tudcd_address_coffin
\renewcommand*{\@addrfield}{%
\move@topt\vskip\useplength{toaddrvpos}%
\vb@t@z{{\setparsizes{\z@}{\z@}{\z@ plus 1fil}\par@updaterelative
  \rlap{\move@topl \hskip\useplength{toaddrhpos}%
  \hcoffin_set:Nn\l__tudcd_addressfield_coffin{\mbox{}}
  \vcoffin_set:Nnn\l__tudcd_backaddress_coffin{\useplength{toaddrwidth}}{
    \def\\{\usekomavar{backaddressseparator}\@ogobble}%
                        \usekomafont{backaddress}%
                        {\usekomavar{backaddress}}%
  }
  \vcoffin_set:Nnn\l__tudcd_address_coffin{\useplength{toaddrwidth}}{
    \usekomafont{addressee}{%
     {\usekomafont{toname}{\usekomavar{toname}\\}}%
     {\usekomafont{toaddress}{\usekomavar{toaddress}\endgraf}}}}
  \coffin_attach:NnnNnnnn
    \l__tudcd_addressfield_coffin{l}{t}
    \l__tudcd_backaddress_coffin{l}{B}
    {0pt}{-7\tudpt}
  \coffin_join:NnnNnnnn
    \l__tudcd_addressfield_coffin{l}{t}
    \l__tudcd_address_coffin{l}{t}
    {0pt}{-4mm-7\tudpt}
  \coffin_typeset:Nnnnn\l__tudcd_addressfield_coffin{l}{t}{0pt}{0pt}
}}}%
\vskip-\useplength{toaddrvpos}\move@frompt%
}
\removereffields
\KOMAoption{refline}{nodate}
\setplength{refhpos}{25mm}
\setplength{refvpos}{94mm}
\setplength{refwidth}{129mm}
\setplength{refaftervskip}{-4mm} % Der Wert ist visuell geschätzt
%% Absenderergänzung
\setplength{locvpos}{52mm-7\tudpt}
\setplength{lochpos}{7mm}
\setplength{locheight}{297mm-52mm-13mm+7\tudpt}
\setplength{locwidth}{43mm}

\coffin_new:N\l__tudcd_location_coffin
\coffin_new:N\l__tudcd_top_location_coffin
\coffin_new:N\l__tudcd_bottom_location_coffin
\newkomavar{toplocation} % Obere Infobox
\newkomavar{bottomlocation} % Untere Infobox
\newkomafont{toplocation}{
\fontsize{7\tudpt}{9\tudpt}\selectfont
\setlength{\parindent}{0pt}
\setlength{\parskip}{9\tudpt}
}
\newkomafont{bottomlocation}{
\color{Brilliantblau}
\fontsize{7\tudpt}{9\tudpt}\selectfont
\setlength{\parindent}{0pt}
\setlength{\parskip}{9\tudpt}
}
\newkomavar{fromentity} % Struktureinheit
\newkomavar{fromposition} % Position in der Fakultät
\setkomavar*{fromphone}{T~}
\setkomavar*{fromfax}{F~}
\setkomavar*{fromaddress}{Besuchsaddresse}
\setkomavar*{yourref}{Aktenzeichen}
\setkomavar{toplocation}{%
\Ifkomavarempty{fromentity}{}{\usekomavar{fromentity} \par }
\group_begin:
\Ifkomavarempty{fromlogo}{}{ \leavevmode \usekomavar{fromlogo} } \par
\group_end:
\Ifkomavarempty{fromname}{}{\usekomavar{fromname}}
\Ifkomavarempty{fromposition}{}{\\ \usekomavar{fromposition}} \par
\Ifkomavarempty{fromphone}{}{\usekomavar*{fromphone}\usekomavar{fromphone}}
\Ifkomavarempty{fromfax}{}{\\ \usekomavar*{fromfax}\usekomavar{fromfax}}
\Ifkomavarempty{fromemail}{}{\\ \usekomavar{fromemail}}
\Ifkomavarempty{fromurl}{}{\\ \usekomavar{fromurl}} \par
\Ifkomavarempty{fromaddress}{}{\usekomavar*{fromaddress} \\ \usekomavar{fromaddress}} \par
\Ifkomavarempty{yourref}{}{\usekomavar*{yourref} \\ \usekomavar{yourref} \\}
\Ifkomavarempty{date}{}{\usekomavar{date}}
}
\box_new:N \l__tudcd_second_logo_box
\cs_new:Nn \__tudcd_second_logo_typeset:n {
  \hbox_set:Nn \l__tudcd_second_logo_box {\noindent #1 }
  % Verhältnis zwischen den Höhen
  \tl_set:Ne \l_tmpa_tl { \dim_ratio:nn { 13 mm } { \dim_max:nn{ 13 mm }{ \box_ht:N \l__tudcd_second_logo_box } } }
  % Verhältnis zwischen den Breiten.
  \tl_set:Ne \l_tmpb_tl { \dim_ratio:nn { 43 mm } { \dim_max:nn{ 43 mm }{ \box_wd:N \l__tudcd_second_logo_box } } }
  % Nutze l3box!
  \box_scale:Nnn \l__tudcd_second_logo_box { min( \l_tmpa_tl ,\l_tmpb_tl) } { min( \l_tmpa_tl, \l_tmpb_tl) }
  % Jetzt hat die Box die Richtige Größe
  \box_use_drop:N\l__tudcd_second_logo_box
}
\NewDocumentCommand\TypesetSecondLogo{m}{
  \__tudcd_second_logo_typeset:n{#1}
}
\newkomavar{tudpostalname} % Postaddressat
\newkomavar{tudpostaladdress} % Postaddresse
\newkomavar{tudtaxid} % Steuerid
\newkomavar{tudturnovertaxid} % Umsatzsteuernummer
\newkomavar{fromiban} % IBAN
\newkomavar{frombic} % BIC
\newkomavar{tudddcbanner} % Verbindung zu DDC Feld
\setkomavar{tudpostalname}{Technische~Universität~Dresden}
\setkomavar{tudpostaladdress}[Postaddresse]{Helmholtzstraße~10 \\ 01069~Dresden}
\setkomavar{backaddress}{\usekomavar{tudpostalname} | \usekomavar{tudpostaladdress}}

\setkomavar{tudtaxid}[Steuernummer]{203/149/02549}
\setkomavar{tudturnovertaxid}[Umsatzsteuer-Id-Nr.]{DE~188~369~991}
\setkomavar{frombank}[Bankverbindung]{Commerzbank~AG \\ Filiale~Dresden}
\setkomavar{fromiban}[IBAN]{DE52~8504~0000~0800~4004~00}
\setkomavar{frombic}[BIC]{COBADEFF850}
\setkomavar{tudddcbanner}{
\vspace{9\tudpt}
\TypesetSecondLogo{\includegraphics[height=12.75mm]{logo/DDC-Logo_RGB_kurz_farbe}}
\vspace{-1.3mm}
Die~TUD~ist~Gründungspartnerin \\
der~Forschungsallianz \\
DRESDEN-concept~e.V.}
\setkomavar{bottomlocation}{%
  \Ifkomavarempty{tudpostaladdress}{}{\usekomavar*{tudpostaladdress} \\ \usekomavar{tudpostaladdress}} \par
  %
  \Ifkomavarempty{tudtaxid}{}{\usekomavar*{tudtaxid} \\ \usekomavar{tudtaxid}}
  \Ifkomavarempty{tudturnovertaxid}{}{\\ \usekomavar*{tudturnovertaxid} \\ \usekomavar{tudturnovertaxid}} \par
  %
  \Ifkomavarempty{frombank}{}{\usekomavar*{frombank} \\ \usekomavar{frombank}}
  %
  %\Ifkomavarempty{tudddcbanner}{}{\vspace*{\dimexpr(2.9mm-\parskip)}}
  \Ifkomavarempty{fromiban}{}{\\[2.9mm] \usekomavar*{fromiban} \\ \usekomavar{fromiban}}
  \Ifkomavarempty{frombic}{}{\\ \usekomavar*{frombic}~\usekomavar{frombic}}\par
  %
  \Ifkomavarempty{tudddcbanner}{}{\usekomavar{tudddcbanner}} \par
}

\setkomavar{location}{
\hcoffin_set:Nn\l__tudcd_location_coffin{\mbox{}}
\vcoffin_set:Nnn\l__tudcd_top_location_coffin{43mm}{
\usekomafont{toplocation}{\usekomavar{toplocation}}
}
\vcoffin_set:Nnn\l__tudcd_bottom_location_coffin{43mm}{
\usekomafont{bottomlocation}{\usekomavar{bottomlocation}}
}

\coffin_attach:NnnNnnnn
  \l__tudcd_location_coffin{l}{t}
  \l__tudcd_top_location_coffin{l}{T}
  {0pt}{-7\tudpt}
\coffin_attach:NnnNnnnn
  \l__tudcd_location_coffin{l}{t}
  \l__tudcd_bottom_location_coffin{l}{B}
  {0pt}{-297mm+52mm+13mm-7\tudpt}
\coffin_typeset:Nnnnn\l__tudcd_location_coffin{l}{t}{0pt}{0pt}
}

%% Textbereich
\usepackage{geometry}
\geometry{
  left=25mm,
  textwidth=129mm,
  footskip=\dimexpr27mm-13mm-7\tudpt\relax%
}
\coffin_new:N\l__tudcd_page_anchor_coffin
\coffin_new:N\l__tudcd_page_number_box_coffin
\newkomafont{lttrpagenumber}{\fontsize{7\tudpt}{9\tudpt}\selectfont}

\setplength{firstfootvpos}{297mm-13mm-7\tudpt}
\setplength{firstfoothpos}{25mm}
\setplength{firstfootwidth}{129mm}
\setkomavar{firstfoot}{
\hcoffin_set:Nn\l__tudcd_page_anchor_coffin{\mbox{}}
\vcoffin_set:Nnn\l__tudcd_page_number_box_coffin{129mm}{\usekomafont{lttrpagenumber}{Seite~\thepage/\letterlastpage}}

\coffin_attach:NnnNnnnn
  \l__tudcd_page_anchor_coffin{l}{t}
  \l__tudcd_page_number_box_coffin{l}{T}
  {0pt}{-7\tudpt}
\coffin_typeset:Nnnnn\l__tudcd_page_anchor_coffin{l}{t}{0pt}{0pt}
}
\setplength{sigindent}{0mm}
\renewcommand\raggedsignature{\raggedright}
%% Option addfield hat nun keinen Effekt mehr, da \@addrfield umdefiniert worden ist.
%% Genausowenig hat Option backaddr keinen Effekt mehr.
%% specialmail ist auch rausgeflogen aus den funktionierenden KOMAVars
\endinput
%%
%% End of file `tudcdlttr.cls'.
