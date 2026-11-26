%%
%% This is file `tudcdreprt.cls',
%% generated with the docstrip utility.
%%
%% The original source files were:
%%
%% tudcd-common.dtx  (with options: `identification,class,pre')
%% tudcd-documents.dtx  (with options: `identification,report')
%% tudcd-common.dtx  (with options: `identification,class,post')
%% tudcd-common.dtx  (with options: `prelim-declaration,class')
%% tudcd-geometry.dtx  (with options: `prelim-declaration,report')
%% tudcd-fonts.dtx  (with options: `prelim-declaration,report')
%% tudcd-colors.dtx  (with options: `prelim-declaration,report')
%% tudcd-pagestyles.dtx  (with options: `prelim-declaration,report')
%% tudcd-elements.dtx  (with options: `prelim-declaration,report')
%% tudcd-common.dtx  (with options: `option,pre,class')
%% tudcd-common.dtx  (with options: `option,peri,class')
%% tudcd-geometry.dtx  (with options: `option-geometry,peri,report')
%% tudcd-fonts.dtx  (with options: `option-useserif,peri,report')
%% tudcd-fonts.dtx  (with options: `option-fontsize,peri,report')
%% tudcd-colors.dtx  (with options: `option,peri,report')
%% tudcd-pagestyles.dtx  (with options: `option-titlepage,peri,report')
%% tudcd-documents.dtx  (with options: `option,peri,report')
%% tudcd-elements.dtx  (with options: `option-ragged,peri,report')
%% tudcd-common.dtx  (with options: `option,post,class')
%% tudcd-common.dtx  (with options: `optionloading,pre,class')
%% tudcd-geometry.dtx  (with options: `optionloading,pre,report')
%% tudcd-common.dtx  (with options: `optionloading,peri,class')
%% tudcd-common.dtx  (with options: `optionloading,post,class')
%% tudcd-common.dtx  (with options: `header,peri,class')
%% tudcd-geometry.dtx  (with options: `header,peri,report')
%% tudcd-fonts.dtx  (with options: `header,peri,report')
%% tudcd-colors.dtx  (with options: `header,peri,report')
%% tudcd-common.dtx  (with options: `baseclassloading,pre,class')
%% tudcd-documents.dtx  (with options: `baseclassloading,peri,report')
%% tudcd-common.dtx  (with options: `baseclassloading,post,class')
%% tudcd-common.dtx  (with options: `body,pre,class')
%% tudcd-fonts.dtx  (with options: `body,peri,report')
%% tudcd-pagestyles.dtx  (with options: `body,peri,report')
%% tudcd-elements.dtx  (with options: `body,peri,report')
%% tudcd-documents.dtx  (with options: `body,peri,report')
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
 \ProvidesExplClass{tudcdreprt}%
{\tudcd@common@date}%
{\tudcd@common@version}%
{Eine Klasse für Broschüren im Corporate Design der TU Dresden}%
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
\NewTemplateType{tudcd/setgeometry}{0}
\dim_new:N\l__tudcd_top_margin_dim
\dim_new:N\l__tudcd_bottom_margin_dim
\dim_new:N\l__tudcd_inner_margin_dim
\dim_new:N\l__tudcd_outer_margin_dim
\dim_new:N\l__tudcd_grid_column_sep_dim
\dim_new:N\l__tudcd_grid_column_width_dim
\dim_new:N\l__tudcd_logoheight_dim
\dim_new:N\l__tudcd_second_logoheight_dim
\str_new:N\l__tudcd_geometry_paper_size_str
\str_set:Nn\l__tudcd_geometry_paper_size_str{a4paper}

\let\tudcdGridColumnwidth\l__tudcd_grid_column_width_dim
\let\tudcdGridColumnsep\l__tudcd_grid_column_sep_dim

\DeclareTemplateInterface{tudcd/setgeometry}{brochuregrid}{0}{
  usemargin : boolean
}
\DeclareTemplateInterface{tudcd/setgeometry}{postergrid}{0}{
  secondlogoline : boolean = false,
  rounded-values : boolean = false
}
\DeclareTemplateInterface{tudcd/setgeometry}{titlepage}{0}{
  secondlogoline : boolean = false,
  backgroundcode : tokenlist = {}
}
\str_new:N\l__tudcd_geometry_instance_name_str
\bool_new:N\l__tudcd_geometry_margin_bool
\bool_set_false:N\l__tudcd_geometry_margin_bool
\bool_new:N\l__tudcd_geometry_twoside_bool
\bool_new:N\l__tudcd_use_seriffont_bool
\dim_const:Nn\c__tudcd_typo_point_dim{73015sp}
\newlength\tudpt%
\setlength\tudpt{\c__tudcd_typo_point_dim}
\str_new:N\g__tudcd_fontsize_str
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
\tl_new:N\l__tudcd_page_color_tl%
\tl_new:N\l__tudcd_titlepage_highlight_color_tl
\tl_new:N\l__tudcd_titlepage_background_color_tl
\tl_new:N\l__tudcd_titlepage_second_background_color_tl

\str_new:N\l__tudcd_titlepage_logo_language_str
\str_new:N\l__tudcd_titlepage_logo_color_str
\str_new:N\l__tudcd_titlepage_logo_model_str
\bool_new:N\l__tudcd_elements_ragged_right_bool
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
  pagelayout.choices:nn = {
    brochure,
    poster,
    koma
  }{
    \str_set_eq:NN \l__tudcd_geometry_instance_name_str \l_keys_choice_tl
  },
  papelayout .initial:n = { brochure },
  a5paper .code:n = { \str_set:Nn\l__tudcd_geometry_paper_size_str{a5paper} },
  a5paper .value_forbidden:n = { true },
  a4paper .code:n = { \str_set:Nn\l__tudcd_geometry_paper_size_str{a4paper} },
  a4paper .value_forbidden:n = { true },
  paper .choices:nn = {
    a5paper, a4paper
  }{
    \str_set_eq:NN \l__tudcd_geometry_paper_size_str \l_keys_choice_tl
  },
  usemargin .bool_set:N = \l__tudcd_geometry_margin_bool,
  usemargin .default:n = { true },
  usemargin .initial:n = { false },
  oneside .code:n = { \bool_set_false:N\l__tudcd_geometry_twoside_bool },
  oneside .value_forbidden:n = { true },
  twoside .code:n = { \bool_set_true:N\l__tudcd_geometry_twoside_bool },
  twoside .value_forbidden:n = { true },
  useseriffont .bool_set:N = \l__tudcd_use_seriffont_bool,
  useseriffont .usage:n = preamble,
  useseriffont .default:n = true,
  useseriffont .initial:n = false,
  fontsize .str_gset:N = \g__tudcd_fontsize_str,
  fontsize .usage:n = load,
  fontsize .value_required:n = true,
  fontsize .initial:n = brochure,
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
  titlepage .code:n = {
    \keys_set:nn{ tudcd / titlepage }{ #1 }
  },
  titlepage/highlight-color .tl_set:N = \l__tudcd_titlepage_highlight_color_tl,
  titlepage/background-color .tl_set:N = \l__tudcd_titlepage_background_color_tl,
  titlepage/secondary-color .tl_set:N = \l__tudcd_titlepage_second_background_color_tl,
  titlepage/logo-language .str_set:N = \l__tudcd_titlepage_logo_language_str,
  titlepage/logo-language .value_required:n = true,
  titlepage/logo-language .initial:o =\l__tudcd_logolang_str,
  titlepage/logo-model .str_set:N = \l__tudcd_titlepage_logo_model_str,
  titlepage/logo-model .value_required:n = true,
  titlepage/logo-model .initial:o =\l__tudcd_logomodel_str,
  titlepage/logo-color .str_set:N = \l__tudcd_titlepage_logo_color_str,
  titlepage/logo-color .value_required:n = true,
  titlepage/logo-color .initial:o =\l__tudcd_logocolor_str,
  unknown .code:n ={\PassOptionsToClass{#1}
 {scrreprt}%
  },
  unknown .default:V = \c_novalue_tl,
  flush-left .bool_set:N = \l__tudcd_elements_ragged_right_bool,
  flush-left .default:n = true,
  flush-left .initial:n = true,
  flush-left .usage:n = preamble,
  no-flush-left .bool_set_inverse:N = \l__tudcd_elements_ragged_right_bool,
  no-flush-left .default:n = true,
  no-flush-left .usage:n = preamble,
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
 \__tudcd_add_to_prohibited_options:n{DIV,BCOR}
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
\msg_new:nnnn{ tudcd }{ geometry/papersizeerror }{
  During~internal~processing~on~line~\msg_line_number: ,~an~illegal~paper~size~option~'#1'~was~encountered.
}{
  This~should~not~happen~during~normal~processing,~please~file~an~Issue~at~<https://github.com/tud-cd/tudcd-scr/issues>
}

\str_if_eq:nVT{koma}\l__tudcd_geometry_instance_name_str{
  %\typeout{Test}
  \PassOptionsToPackage{usegeometry,DIV=calc}{typearea}
}
\RequirePackage[paper=\str_use:N\l__tudcd_geometry_paper_size_str]{geometry}


\DeclareTemplateCode{tudcd/setgeometry}{brochuregrid}{0}
{
  usemargin = \l_tmpa_bool
}{
  \str_case:VnF\l__tudcd_geometry_paper_size_str{
    {a5paper}{
%% Diese Größen wurden mittels Skalierung ermittelt, daher können die sich noch ändern!
      \dim_set:Nn\l__tudcd_top_margin_dim{10.6mm}
      \dim_set:Nn\l__tudcd_bottom_margin_dim{18.1mm}
      \dim_set:Nn\l__tudcd_inner_margin_dim{10.6mm}
      \dim_set:Nn\l__tudcd_outer_margin_dim{7.5mm}
      \dim_set:Nn\l__tudcd_logoheight_dim{14.1mm}
      \dim_set:Nn\l__tudcd_second_logoheight_dim{10.6mm}
      \dim_set:Nn\l__tudcd_grid_column_sep_dim{3.5mm}
      \bool_if:nTF\l_tmpa_bool{ % Use the Margin
        \dim_set:Nn\l__tudcd_grid_column_width_dim{148mm/5-\l__tudcd_inner_margin_dim/5-\l__tudcd_outer_margin_dim/5-4\l__tudcd_grid_column_sep_dim/5} % A5= 148 x 210
        \dim_set:Nn\marginparwidth{\l__tudcd_grid_column_width_dim}%
        \dim_set:Nn\marginparsep{\l__tudcd_grid_column_sep_dim}%
      }{ % Do not use the margin
        \dim_set:Nn\l__tudcd_grid_column_width_dim{148mm/4-\l__tudcd_inner_margin_dim/4-\l__tudcd_outer_margin_dim/4-3\l__tudcd_grid_column_sep_dim/4}
        \dim_set:Nn\marginparwidth{0pt}%
        \dim_set:Nn\marginparsep{0pt}%
      }
    }
    {a4paper}{
      \dim_set:Nn\l__tudcd_top_margin_dim{15mm}
      \dim_set:Nn\l__tudcd_bottom_margin_dim{23.767mm}
      \dim_set:Nn\l__tudcd_inner_margin_dim{15mm}
      \dim_set:Nn\l__tudcd_outer_margin_dim{10mm}
      \dim_set:Nn\l__tudcd_logoheight_dim{19.0mm}
      \dim_set:Nn\l__tudcd_second_logoheight_dim{15mm}
      \dim_set:Nn\l__tudcd_grid_column_sep_dim{6mm}
      \bool_if:nTF\l_tmpa_bool{ % Use the Margin
        \dim_set:Nn\l__tudcd_grid_column_width_dim{210mm/5-\l__tudcd_inner_margin_dim/5-\l__tudcd_outer_margin_dim/5-4\l__tudcd_grid_column_sep_dim/5} % A4= 148 x 210
        \dim_set:Nn\marginparwidth{\l__tudcd_grid_column_width_dim}%
        \dim_set:Nn\marginparsep{\l__tudcd_grid_column_sep_dim}%
      }{ % Do not use the margin
        \dim_set:Nn\l__tudcd_grid_column_width_dim{210mm/4-\l__tudcd_inner_margin_dim/4-\l__tudcd_outer_margin_dim/4-3\l__tudcd_grid_column_sep_dim/4}
        \dim_set:Nn\marginparwidth{0pt}%
        \dim_set:Nn\marginparsep{0pt}%
      }
    }
  }{
\msg_error:nnV{ tudcd }{geometry/papersizeerror}\l__tudcd_geometry_paper_size_str
  }
  \bool_if:nTF{\l_tmpa_bool}{% use the margin
    \bool_if:nTF{\l__tudcd_geometry_twoside_bool}{
      \geometry{
        includemp,
        twoside,
        paper=\str_use:N\l__tudcd_geometry_paper_size_str,
        inner=\dim_use:N\l__tudcd_inner_margin_dim,
        outer=\dim_use:N\l__tudcd_outer_margin_dim,
        top=\dim_use:N\l__tudcd_top_margin_dim,
        bottom=\dim_use:N\l__tudcd_bottom_margin_dim
      }
    }{
      \geometry{
        includemp,
        paper=\str_use:N\l__tudcd_geometry_paper_size_str,
        inner=\dim_use:N\l__tudcd_inner_margin_dim,
        outer=\dim_use:N\l__tudcd_outer_margin_dim,
        top=\dim_use:N\l__tudcd_top_margin_dim,
        bottom=\dim_use:N\l__tudcd_bottom_margin_dim
      }
    }
  }{
    \bool_if:nTF{\l__tudcd_geometry_twoside_bool}{
      \geometry{
        twoside,
        paper=\str_use:N\l__tudcd_geometry_paper_size_str,
        inner=\dim_use:N\l__tudcd_inner_margin_dim,
        outer=\dim_use:N\l__tudcd_outer_margin_dim,
        top=\dim_use:N\l__tudcd_top_margin_dim,
        bottom=\dim_use:N\l__tudcd_bottom_margin_dim
      }
    }{
      \geometry{
        paper=\str_use:N\l__tudcd_geometry_paper_size_str,
        inner=\dim_use:N\l__tudcd_inner_margin_dim,
        outer=\dim_use:N\l__tudcd_outer_margin_dim,
        top=\dim_use:N\l__tudcd_top_margin_dim,
        bottom=\dim_use:N\l__tudcd_bottom_margin_dim
      }
    }
  }
}
\DeclareTemplateCode{tudcd/setgeometry}{postergrid}{0}
{
  secondlogoline = \l_tmpa_bool,
  rounded-values = \l_tmpb_bool
}{

}
\DeclareTemplateCode{tudcd/setgeometry}{titlepage}{0}
{
  secondlogoline = \l_tmpa_bool,
  backgroundcode = \l_tmpa_tl
}{

}
\DeclareInstance{tudcd/setgeometry}{margintrue}{brochuregrid}{
  usemargin = true
}
\DeclareInstance{tudcd/setgeometry}{marginfalse}{brochuregrid}{
  usemargin = false
}

\DeclareInstance{tudcd/setgeometry}{conforming}{postergrid}{
  rounded-values = true
}

\hook_gput_code:nnn{begindocument/before}{setgeometry}{
  \bool_if:nTF{\l__tudcd_geometry_margin_bool}{
    \UseInstance{tudcd/setgeometry}{margintrue}
  }{
    \UseInstance{tudcd/setgeometry}{marginfalse}
  }
  \IfPackageLoadedT{multicol}{
    \setlength\columnwidth{\dimexpr(2\l__tudcd_grid_column_width_dim+\l__tudcd_grid_column_sep_dim)}
    \setlength\columnsep{\dimexpr(1\l__tudcd_grid_column_sep_dim)}
  }
}
\msg_new:nnnn{ tudcd }{ font/fontsizeparseerror }{ Illegal~value~'#1'~for~document~option~fontsize~given! }{
  During~the~option~processing~of~the~option~'fontsize',~an~illegal~value~'#1'~was~encountered. \\ \\

  If~you~think~this~message~not~correct,~please~open~an~issue~at~<https://github.com/tud-cd/tudcd-scr/issues>
}
\msg_new:nnn{ tudcd }{ font/fontsizetudcdinfo }{ Parsed~value~'#1',~passing~value~'#2'~to~KOMA~Script. }
\bool_new:N\l__tudcd_option_was_parsed_bool%
\bool_set_false:N\l__tudcd_option_was_parsed_bool%
\bool_if:nT{!\l__tudcd_option_was_parsed_bool && \str_if_eq_p:Vn\g__tudcd_fontsize_str{brochure}}{
  \let\normalsize\@undefined
  \DeclareRobustCommand\normalsize{
    %\@setfontsize\normalsize{9\tudcd@font@pt}{12\tudcd@font@pt}%
    \@setfontsize\normalsize{657128sp}{876168sp}
    %\abovedisplayskip 9pt plus 2pt minus 5pt%
    %\abovedisplayshortskip 9pt plus 2pt minus 2pt%
    %\belowdisplayshortskip 9pt plus 3.5pt minus 3pt%
    %\belowdisplayskip\abovedisplayskip%
    %\let\@listi\@listI
  }%
  \let\small\@undefined
  \DeclareRobustCommand\small{
    %\@setfontsize\small{8\tudcd@font@pt}{10\tudcd@font@pt}%
    \@setfontsize\small{584112sp}{730140sp}
    %\abovedisplayskip 9pt plus 2pt minus 5pt%
    %\abovedisplayshortskip 9pt plus 2pt minus 2pt%
    %\belowdisplayshortskip 9pt plus 3.5pt minus 3pt%
    %\belowdisplayskip\abovedisplayskip%
    %\def\@listi{\leftmargin\leftmargini
    %  \topsep 4pt plus 2pt minus 2pt
    %  \parsep 2pt plus 1pt minus 1pt
    %  \itemsep \parsep}%
  }
  \let\footnotesize\@undefined
  \DeclareRobustCommand\footnotesize{%
  %\@setfontsize\footnotesize{7\tudcd@font@pt}{9\tudcd@font@pt}%
  \@setfontsize\footnotesize{511098sp}{657126sp}%
  %\abovedisplayskip 6\p@ \@plus2\p@ \@minus4\p@
  %\abovedisplayshortskip \z@ \@plus\p@
  %\belowdisplayshortskip 3\p@ \@plus\p@ \@minus2\p@
  %\def\@listi{\leftmargin\leftmargini
  %  \topsep 3\p@ \@plus\p@ \@minus\p@
  %  \parsep 2\p@ \@plus\p@ \@minus\p@
  %  \itemsep \parsep}%
  }
  %
  %\def\@listi{\leftmargin\leftmargini
  %    \parsep 4\p@ \@plus2\p@ \@minus\p@
  %    \topsep 8\p@ \@plus2\p@ \@minus4\p@
  %    \itemsep4\p@ \@plus2\p@ \@minus\p@}
  %
  \let\scriptsize\@undefined
  \DeclareRobustCommand\scriptsize{\@setfontsize\scriptsize{438084sp}{511098sp}}
  \let\tiny\@undefined
  \DeclareRobustCommand\tiny{\@setfontsize\tiny {365070sp} {438084sp}}
  \let\large\@undefined
  \DeclareRobustCommand\large{\@setfontsize\large {803154sp}{1095210sp}}
  \let\Large\@undefined
  \DeclareRobustCommand\Large{\@setfontsize\Large {876168sp}{1095210sp}}
  \let\LARGE\@undefined
  \DeclareRobustCommand\LARGE{\@setfontsize\LARGE {1095210sp}{1314252sp}}
  \let\huge\@undefined
  \DeclareRobustCommand\huge{\@setfontsize\huge {1314252sp}{1606308sp}}
  \let\Huge\@undefined
  \DeclareRobustCommand\Huge{\@setfontsize\Huge {1606308sp}{1752336sp}}
  % Manual Fontsizesetting 9pt
  \msg_info:nnVn{ tudcd }{ font/fontsizetudcdinfo } \g__tudcd_fontsize_str {657128sp}
  \bool_set_true:N\l__tudcd_option_was_parsed_bool
  \PassOptionsToClass{fontsize=657128sp}
   {scrreprt}%
}
\let\SubHIIgroesse\@undefined
\DeclareRobustCommand\SubHIIgroesse{\@setfontsize\SubHIIgroesse{11\tudpt}{12\tudpt}}
\let\ZitatGrossgroesse\@undefined
\DeclareRobustCommand\ZitatGrossgroesse{\@setfontsize\ZitatGrossgroesse{57\tudpt}{60\tudpt}}
\bool_if:nT{!\l__tudcd_option_was_parsed_bool}{

  \str_set:Ne\l_tmpa_str{
    \str_range:Nnn\g__tudcd_fontsize_str{-5}{-1}
  }
  \str_set_eq:NN\l_tmpb_str\g__tudcd_fontsize_str%
  \str_if_eq:VnTF\l_tmpa_str{tudpt}{
    % Entferne das tudpt
    \str_remove_once:Nn\l_tmpb_str{tudpt}
    % Anschließend bastel einen Ausdruck daraus
    \dim_set:Nn\l_tmpa_dim{\c__tudcd_typo_point_dim * \str_use:N\l_tmpb_str}

    \msg_info:nnVV{ tudcd }{ font/fontsizetudcdinfo }\g__tudcd_fontsize_str\l_tmpa_dim
    \bool_set_true:N\l__tudcd_option_was_parsed_bool
    \tl_set:Ne\l_tmpa_tl{\exp_not:o{\dim_use:N\l_tmpa_dim}}
    \tl_set:Ne\l_tmpa_tl{\exp_not:n{\PassOptionsToClass}{fontsize=\exp_not:o{\l_tmpa_tl}}}
    \tl_put_right:Nn\l_tmpa_tl{
   {scrreprt}%
    }
    \tl_use:N\l_tmpa_tl
  }{
    \msg_info:nnVV{ tudcd }{ font/fontsizetudcdinfo }\g__tudcd_fontsize_str\g__tudcd_fontsize_str
    \bool_set_true:N\l__tudcd_option_was_parsed_bool

    \tl_set:Ne\l_tmpa_tl{\exp_not:n{\PassOptionsToClass}{fontsize=\exp_not:o{\g__tudcd_fontsize_str}}}
    \tl_put_right:Nn\l_tmpa_tl{
   {scrreprt}%
    }
    \tl_use:N\l_tmpa_tl
  }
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
 \LoadClass{scrreprt}%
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
\RequirePackage{graphicx}
\RequirePackage{qrcode}
\RequirePackage{xurl}
\RequirePackage{scrlayer-scrpage}

  \DeclareLayer[
    align=tl,
    area={\l__tudcd_inner_margin_dim}{\l__tudcd_top_margin_dim}{\textwidth}{2\l__tudcd_logoheight_dim},
    contents={\__tudcd_typeset_logo:n{1.13\l__tudcd_logoheight_dim}},
    foreground
  ]{tudcdpage.logo}
  \DeclareLayer[
    align=bl,
    area={\l__tudcd_inner_margin_dim}{\paperheight-\l__tudcd_inner_margin_dim-\l__tudcd_second_logoheight_dim}{\textwidth}{\l__tudcd_second_logoheight_dim},
    contents={},
    foreground
  ]{tudcdpage.zweitlogo.oben}
  \DeclareLayer[
    align=bl,
    area={\l__tudcd_inner_margin_dim}{\paperheight-\l__tudcd_inner_margin_dim}{\textwidth-\l__tudcd_grid_column_width_dim-\l__tudcd_grid_column_sep_dim}{\l__tudcd_second_logoheight_dim},
    contents={},
    foreground
  ]{tudcdpage.zweitlogo.unten}
  \DeclareLayer[
    align=bl,
    area={\l__tudcd_inner_margin_dim+3\l__tudcd_grid_column_sep_dim+3\l__tudcd_grid_column_width_dim}{\paperheight-\l__tudcd_inner_margin_dim}{\l__tudcd_grid_column_width_dim}{\l__tudcd_second_logoheight_dim},
    contents={\hfill\fontsize{7\tudpt}{9\tudpt}\selectfont\color{Brilliantblau} \url{https://tu-dresden.de}\hfill\raisebox{0.25\layerheight}{\qrcode[height=0.6667\layerheight]{https://tu-dresden.de}}},
    foreground
  ]{tudcdpage.qrcode}
\DeclarePageStyleByLayers{tudcdheadings}{
  scrheadings.head.odd,
  scrheadings.head.even,
  scrheadings.head.oneside,
  scrheadings.head.below.line,
  scrheadings.foot.above.line,
  scrheadings.foot.odd,
  scrheadings.foot.even,
  scrheadings.foot.oneside
} % Kolumnentitel
\DeclarePageStyleByLayers{plain.tudcdheadings}{
  scrheadings.foot.above.line,
  scrheadings.foot.odd,
  scrheadings.foot.even,
  scrheadings.foot.oneside
} % ohne Kolumnentitel
\DeclarePageStyleByLayers{tudcdtitlepage}{
  tudcdpage.logo,
  tudcdpage.zweitlogo.oben,
  tudcdpage.zweitlogo.unten,
} % Titelseiten
\DeclarePageStyleByLayers{tudcdtitleheadpage}{
  tudcdpage.logo,
} % Titelseiten
\DeclarePageStyleByLayers{tudcdquotepage}{}
  \DeclareLayer[
    align=tl,
    area={0pt}{0pt}{\paperwidth}{\paperheight},
    contents={\noindent\tl_if_blank:VF{\l__tudcd_page_color_tl}{\color_select:V{\l__tudcd_page_color_tl} \rule{\layerwidth}{\layerheight}}},
    background
  ]{tudcdpage.pagecolor}
\AddLayersToPageStyle{@everystyle@}{tudcdpage.pagecolor}
\pagestyle{plain.tudcdheadings}
\renewcommand{\chapterpagestyle}{plain.tudcdheadings}
\NewDocumentEnvironment{tudcdtitlepage}{ o }
  {
  \group_begin:
  \IfValueT{#1}{
    \keys_set:nn{ tudcd/titlepage }{ #1 }
  }%
  \tl_set_eq:NN\l__tudcd_highlight_color_tl\l__tudcd_titlepage_highlight_color_tl
  \tl_log:N\l__tudcd_titlepage_background_color_tl
  \tl_set_eq:NN\l__tudcd_page_color_tl\l__tudcd_titlepage_background_color_tl
  %
  \str_set_eq:NN\l__tudcd_logolang_str\l__tudcd_titlepage_logo_language_str
  \str_set_eq:NN\l__tudcd_logocolor_str\l__tudcd_titlepage_logo_color_str
  \str_set_eq:NN\l__tudcd_logomodel_str\l__tudcd_titlepage_logo_model_str
  %
  \newgeometry{%
    inner=\l__tudcd_inner_margin_dim,%
    outer=\l__tudcd_outer_margin_dim,%
    top=\l__tudcd_top_margin_dim,%
    bottom=\l__tudcd_bottom_margin_dim%
  }%
  \thispagestyle{tudcdtitlepage}%
  \vspace*{2\l__tudcd_logoheight_dim}%
  }
  {
  \vfill%
  \vspace*{2\l__tudcd_logoheight_dim}%
  \clearpage
  \group_end:
  \restoregeometry%
} % zurücksetzen auf die alte Geometrie
\NewDocumentEnvironment{tudcdquotepage}{ o }{
  \clearpage%
\group_begin:
  \IfValueT{#1}{
    \tudcd@set@pagecolor{#1}%
  }%
  \newgeometry{%
    inner=\l__tudcd_inner_margin_dim,%
    outer=\l__tudcd_outer_margin_dim,%
    top=\l__tudcd_top_margin_dim,% Oberer Abstand + Schutzraum
    bottom=\l__tudcd_bottom_margin_dim%
  }%
  \thispagestyle{tudcdquotepage}%
  }%
{%
\group_end:
\restoregeometry%
} % zurüksetzen auf die alte Geometrie
\RequirePackage{ragged2e}
\hook_gput_code:nnn{begindocument/end}{set-tudcd-raggedright}{
  \bool_if:nT{\l__tudcd_elements_ragged_right_bool}{
    \RaggedRight%
  }
}
\newlength\tudcd@elements@height%
\newsavebox\tudcd@elements@chaptertitlebox%
%% Ebene, Nummer, Text
\renewcommand{\chapterlinesformat}[3]{%
\savebox{\tudcd@elements@chaptertitlebox}{\parbox[t][0pt][t]{\linewidth}{\color_ensure_current:\raggedchapter\@hangfrom{#2}{#3}}}%
\setlength\tudcd@elements@height{\dimexpr(\ht\tudcd@elements@chaptertitlebox+\dp\tudcd@elements@chaptertitlebox)}% Hier ist die komplette Höhe des Titels
\global\tudcd@elements@height=\tudcd@elements@height%
\makebox(\linewidth,0pt)[lt]{%
  \usebox{\tudcd@elements@chaptertitlebox}%
}%
}%
\RedeclareSectionCommand[
  beforeskip=0pt,%
  afterskip=12cm,%
  afterindent=false,
]{chapter}
\setkomafont{chapter}{\huge\__tudcd_select_highlight_color:\bfseries\sffamily}
\setkomafont{section}{\LARGE\__tudcd_select_highlight_color:\bfseries\sffamily}
\setkomafont{subsection}{\Large\__tudcd_select_highlight_color:\bfseries\sffamily}
\setkomafont{subsubsection}{\normalsize\__tudcd_select_highlight_color:\bfseries\sffamily}
\setkomafont{paragraph}{\normalsize\__tudcd_select_highlight_color:\bfseries}
\newkomafont{marginote}{\footnotesize}
\setkomafont{footnote}{\footnotesize\upshape}
\setkomafont{title}{\fontsize{44\tudpt}{45\tudpt}\selectfont\__tudcd_select_highlight_color:\sffamily\bfseries}
\setkomafont{subtitle}{\fontsize{25\tudpt}{30\tudpt}\selectfont\__tudcd_select_highlight_color:\sffamily}
\setkomafont{author}{\sffamily\__tudcd_select_highlight_color:\LARGE}
\setkomafont{subject}{\normalfont\__tudcd_select_highlight_color:\LARGE}
\setkomafont{date}{\__tudcd_select_highlight_color:\LARGE}
\newkomafont{entity}{\fontsize{10\tudpt}{12\tudpt}\selectfont\sffamily}
\newcommand{\defineparameter}[2][]{%
  \expandafter\def\csname tudcd@#2\endcsname{#1}%
  \expandafter\NewDocumentCommand\csname #2\endcsname{O{##2} m}{%
    \expandafter\def\csname tudcd@#2\endcsname{##2}%
  }%
}
\defineparameter{entity}
\providecommand{\maketitle}{}
\renewcommand{\maketitle}{%
\begin{tudcdtitlepage}

  \group_begin:
  \raggedright%

  \vspace*{2\l__tudcd_logoheight_dim}%

  {\usekomafont{titlehead}\noprotrusion\noindent\@titlehead\par}

  {\usekomafont{title}\noprotrusion\noindent\@title\par}

  {\usekomafont{subtitle}\noprotrusion\noindent\@subtitle\par}

  {\usekomafont{subject}\noprotrusion\noindent\@subject\par}

  \bigskip

  {\usekomafont{author}\noprotrusion\noindent\@author\par}

  \bigskip

  {\usekomafont{date}\noprotrusion\noindent\@date\par}

  \vfill

  \group_end:
\end{tudcdtitlepage}
}%
\msg_new:nnnn{ tudcd }{ illegalpackageerror }
{ You've~loaded~package~'#1'.~It~is~incompatible~with~'#2'! }
{ #3 \\ If~you~need~functionality~not~supplied~by~'#2',~please~open~an~issue~at~<https://github.com/tud-cd/tudcd-scr/issues> }
\msg_new:nnnn{ tudcd }{ internalpackageerror }
{ You've~loaded~package~'#1'.~Its~functionality~is~already~included~in~'#2'! }
{ If~some~functionality~is~not~supplied~by~'#2',~please~open~an~issue~at~<https://github.com/tud-cd/tudcd-scr/issues> }
\hook_gput_code:nnn{begindocument/before}{illegalpackageloading}{
\IfPackageLoadedT{fancyhdr}{
  \msg_error:nnnnn{tudcd}{illegalpackageerror}{fancyhdr}
 {tudcdreprt}%
 { fancyhdr~is~incompatible~with~the~underlying~KOMA~Script~class.~See~the~KOMA~Script~documentation~for~more~details.}
}
\IfPackageLoadedT{tudcdcolor}{
  \msg_error:nnnn{tudcd}{internalpackageerror}{tudcdcolor}
 {tudcdreprt}%
}
\IfPackageLoadedT{tudcdfonts}{
  \msg_error:nnnn{tudcd}{internalpackageerror}{tudcdfonts}
 {tudcdreprt}%
}
}
\endinput
%%
%% End of file `tudcdreprt.cls'.
