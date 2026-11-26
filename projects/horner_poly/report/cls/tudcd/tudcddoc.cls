%%
%% This is file `tudcddoc.cls',
%% generated with the docstrip utility.
%%
%% The original source files were:
%%
%% tudcd-doc.dtx  (with options: `doc')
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
\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{tudcddoc}[Dokumentationsklasse von Jochen Diepelt]
\RequirePackage{scrlfile}
\ReplaceClass{article}{scrartcl}
\BeforePackage{doc}{\let\oldmaketitle\maketitle}

\DeclareOption*{\PassOptionsToClass{\CurrentOption}{ltxdoc}}

\ProcessOptions\relax

\LoadClass{ltxdoc}
\let\maketitle\oldmaketitle
\RequirePackage[nolisting]{codedescribe}%
\RequirePackage{hvlogos}% Herbert Voß Logos
\RequirePackage{xcolor}%
\RequirePackage{tudcdcolor}%
\RequirePackage{tudcdfonts}%
\RequirePackage{csquotes}%
\RequirePackage{siunitx}%
\DeclareSIUnit{\texsp}{sp}
\DeclareSIUnit{\texbp}{bp}
\DeclareSIUnit{\texpt}{pt}
\RequirePackage[style=numeric]{biblatex}
\RequirePackage{float}
\addbibresource{source.bib}
\selectcolormodel{rgb}
\ExplSyntaxOn
\__codedesc_object_define:nnn{class}{pkg}{color=Dunkelblau}
\__codedesc_object_define:nnn{hook}{code}{color=Rot1}
\__codedesc_object_define:nnn{socket}{code}{color=Oliv1}
\__codedesc_object_define:nnn{plug}{code}{color=Oliv1}
%%\defobjectfmt{class}{pkg}{color=Violett1} Tippfehler
\tl_set:Nn \__codedesc_metacolor_tl: { \color{red} }
\ExplSyntaxOff
\newcommand{\dmacro}[1]{\tsobj[macro]{#1}}%
\NewDocumentCommand{\dpkg}{o m}{\IfNoValueTF{#1}{\tsobj[pkg]{#2}~\cite{ctan-#2}}{\tsobj[pkg]{#2}#1}}%
\newcommand{\dhook}[1]{\tsobj[hook]{#1}}%
\newcommand{\dsocket}[1]{\tsobj[socket]{#1}}%
\newcommand{\dplug}[1]{\tsobj[plug]{#1}}%
\newcommand{\doptionglobal}[1]{\tsobj[option]{#1}}%
\newcommand{\doption}[1]{\tsobj[option]{#1}}%
\newcommand{\dkey}[1]{\tsobj[key]{#1}}
\newcommand{\denv}[1]{\tsobj[env]{#1}}%
\newcommand{\dcode}[1]{\tsobj[code]{#1}}%
\newcommand{\tstuddocglobaloption}[2][]{
\tsobj[macro]{\documentclass}[\tsobj[key]{#2}\IfArgIsEmpty{#1}{}{=\tsobj[option, meta or]{#1}}]\tsargs[marg]{Klassenname}
}
\newcommand{\tstuddoclateoption}[1]{
\tsobj[macro]{\documentclass}[\tsobj[key]{#1}=\tsargs[val]{Wert}]\tsargs[marg]{Klassenname}%
\tsobj[macro]{\TUDCDOption}\{\tsobj[key]{#1}\}\tsargs[marg]{Wert}%
}
\newcommand\tstuddocif[1]{
\tsobj[macro]{\ #1true}%

\tsobj[macro]{\ #1false}%

\dots%

\tsobj[macro]{\if#1}%

\dots%

\tsobj[macro]{\else}%

\dots%

\tsobj[macro]{\fi}%
}
\newcommand\tstuddochook[1]{%
\tsobj[macro]{\AddToHook}\{\tsobj[hook]{#1}\}\tsargs[oarg]{Bezeichnung}\tsargs[marg]{Code}%

\tsobj[macro]{\DeclareHookRule}\{\tsobj[hook]{#1}\}\tsargs[marg]{Bezeichnung1,Relation,Bezeichnung2}%
}%
\newcommand\tstuddocsocket[2]{%
\tsobj[macro]{\UseSocket}%
\{\tsobj[socket]{#1}\}#2

\tsobj[macro]{\NewSocketPlug}%
\{\tsobj[socket]{#1}\}\tsargs[marg]{Steckername,Code}

\tsobj[macro]{\AssignSocketPlug}%
\{\tsobj[socket]{#1}\}\tsargs[marg]{Steckername}
}
\newcommand\tstuddocplug[2]{%
\tsobj[macro]{\AssignSocketPlug}\{\tsobj[socket]{#1}\}\{\tsobj[plug]{#2}\}
}
\newcommand{\TUD}{TUD}
\newcommand{\TUDCDScript}{TUDCD-Script}
\newcommand{\CD}{CD}
\RequirePackage[microtype=false]{zebra-goodies}
\let\comment\zebracomment%

\addtotoclist[float]{lotest}
\setuptoc{lotest}{leveldown,numberline}
\unsettoc{lotest}{totoc}
\addtocontents{lotest}{\protect\value{tocdepth}=0}
\newcounter{testnumber}
\DeclareDocumentCommand\testsection{m}{
  \refstepcounter{testnumber}
  \minisec{\makebox[0ex][r]{Test~\thetestnumber :~}~#1}
  \addtocontents{lotest}{Test~\thetestnumber :~#1 \hfill \thepage \\}%%[\thetestnumber]{#1}
}
\NewDocumentEnvironment{unittest}{m m}{
\testsection{#2}%
}{
\vspace{\baselineskip}%
}
\DeclareDocumentCommand\listoftests{}{
  \listoftoc[Verzeichnis der Tests]{lotest}
}
\endinput
%%
%% End of file `tudcddoc.cls'.
