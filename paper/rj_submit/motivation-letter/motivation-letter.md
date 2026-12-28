---
output: pdf_document
fontsize: 12pt
---

\thispagestyle{empty}
\today

The Editor
The R Journal
\bigskip

Dear Editor,
\bigskip

Please consider the article *Yieldcurves: Yield Curve Fitting, Analysis, and Decomposition in R* for publication in the R Journal.

The `yieldcurves` package starts from published yields and computes the quantities used in fixed-income work: Nelson-Siegel, Svensson, and cubic-spline curves; forward rates, discount factors, and par or zero rates; duration, convexity, Z-spreads, and key rate durations; carry and roll-down; and principal components of a series of curves. Several CRAN packages fit yield curves (`YieldCurve`, `fBonds`, `fixedincome`, `ycevo`) or price bonds (`jrvFinance`, `RQuantLib`). None of them has a function for Z-spreads, key rate durations, carry and roll-down, or principal components of curves. In `yieldcurves` each curve can record how its rates are compounded, and every function then reads them that way.

The paper checks the package against the zero-coupon curves published by the Federal Reserve Board, applies it to US Treasury yields from 1981 to 2026, and shows where fitted parameters and forward rates should not be taken literally. It should interest readers who work with interest rates in research, asset management, and central banking, and those who teach the subject.

The manuscript has not been published in a peer-reviewed journal, is not currently under review elsewhere, and all rights to submit rest with the sole author.

\bigskip
\bigskip

Regards,
\bigskip
\bigskip

Charles Coverdale
London, United Kingdom
charles.f.coverdale@gmail.com
