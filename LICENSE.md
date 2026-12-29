# Objective Holdings Source-Available License

Version 1.0 (`LicenseRef-Objective-Holdings-SAL-1.0`), effective 2026-12-29.

Copyright (c) 2026 Objective Holdings Inc. All rights reserved except as granted below.

This is a source-available license. It is not an open source license, and the Software is not open source software.

## Plain-language summary

This summary helps you read the license. It is not part of the license, it grants no rights, and the legal text below
controls in every case.

- You may use the Software for free, as an individual or as an organization, until your organization together with
  every company it controls, is controlled by, or shares control with either earns more than US$30,000,000 in a fiscal
  year, or raises more than US$30,000,000 of equity or debt financing in a fiscal year. After that you need a paid
  commercial license. You get 90 days to arrange it.
- If you only want to implement a specification that we publish under our separate specification license (for example the
  OpenTransport specification or the OpenProofs evidence file format), that license applies instead, and it is free for
  everyone.
- What OpenProofs produces from your own code belongs to you.
- You may use the Software as a dependency of your own product or service, and ship it inside that product, unmodified
  and with this license kept.
- You may not fork it, copy it into a new library, port it, translate it to another language, or build a competing
  library or hosted service from it, whether by hand or with an AI tool. The single exception is a short-lived fork
  made only to send us a pull request.
- You may make small private fixes for your own use (bugs, security, building on your platform). You may not publish them
  or turn them into features.
- Contributions are welcome under our Contributor License Agreement.
- No trademark rights, no warranty, and very limited liability.

## 1. Definitions

In this License:

1. **"Licensor"** means Objective Holdings Inc. and its successors and assigns.
2. **"Software"** means the material that Licensor makes available under this License in a given release or repository
   revision, in source or object form, including source code, compiled binaries, packages, code generators and their
   templates, build scripts, tests, test data, schemas, specifications, documentation and examples, and every part,
   copy, release and later version of them that Licensor makes available under this License. Third-Party Components
   are excluded (Section 11).
3. **"Licensee"** or **"you"** means the individual or Legal Entity that exercises any right under this License. When an
   individual acts for or on behalf of a Legal Entity (for example as its employee, officer, contractor or agent),
   the Legal Entity is the Licensee for that use, and the individual may use the Software only as that Legal Entity
   may.
4. **"Legal Entity"** means any company, corporation, partnership, trust, foundation, association, cooperative,
   government body, agency or instrumentality, or other organization, whether or not incorporated or for profit.
5. **"Affiliate"** means any Legal Entity that, directly or indirectly, through one or more intermediaries, Controls, is
   Controlled by, or is under common Control with the Licensee. **"Control"** means (a) ownership of more than 50% of the
   voting securities, voting rights or economic interests of a Legal Entity, or (b) the power, by contract, voting
   arrangement, board appointment or otherwise, to direct or cause the direction of the management or policies of a
   Legal Entity. Individuals or Legal Entities that act together under an agreement or understanding are treated as one
   person for measuring Control. The Licensee and all its Affiliates together are the **"Licensee Group"**.
6. **"Gross Revenue"** means, for a Fiscal Year:
   1. for a Licensee Group that includes a Legal Entity other than a government body: the consolidated total revenue
      and other income (gross, before any deduction for costs, expenses, taxes or discounts other than sales taxes
      collected for a government), including government and philanthropic grants, subsidies and awards, of all members
      of the Licensee Group, whether or not they prepare consolidated statements, eliminating only amounts received from
      other members of the Licensee Group;
   2. for a non-profit, charity, foundation, university or similar organization: its total annual gross receipts from all
      sources, including grants, donations, contributions, membership fees, program revenue and investment income;
   3. for a government body, agency or instrumentality: the greater of its total annual budget appropriations and its total
      annual expenditure;
   4. for an individual acting on the individual's own account and not for a Legal Entity: the individual's total gross income from
      all sources for the calendar year, as reported or required to be reported for tax purposes.

   Amounts in another currency are converted to United States dollars at the average of the daily exchange rates
   published by the Board of Governors of the Federal Reserve System (or, if it publishes none for that currency, by a
   central bank or recognized financial data provider selected by Licensor in good faith) for that Fiscal Year. The same
   conversion applies to Capital Raised.

   **"Capital Raised"** means, for a Fiscal Year, the total amount of financing actually received during that Fiscal
   Year (in cash, or in other assets or services valued at fair market value when received) by all members of the
   Licensee Group from persons outside the Licensee Group, counted when received and not when committed, consisting of:

   1. **equity financing**: consideration for the issue of shares, stock, membership or partnership interests, units or
      other equity, or of any instrument convertible into or exchangeable for equity (including simple agreements for
      future equity, convertible notes, warrants and options when exercised), and capital contributions; and
   2. **debt financing**: principal received under loans, notes, bonds, debentures, venture debt, revenue-based
      financing, credit facilities (as drawn) and any other borrowing of money.

   Capital Raised excludes: (a) trade credit, accounts payable and customer prepayments arising in the ordinary course
   of business; (b) principal of a new borrowing to the extent it is used within 90 days to repay principal of an
   existing borrowing that was itself counted as Capital Raised in an earlier Fiscal Year; (c) amounts received from
   another member of the Licensee Group; and (d) grants, subsidies, awards and donations, which count as Gross Revenue
   instead. Capital Raised does not apply to an individual acting on the individual's own account or to a government
   body, agency or instrumentality.
7. **"Fiscal Year"** means the Licensee Group's fiscal year for financial reporting, or the calendar year if it has none
   or if the members of the Licensee Group use different fiscal years. A **"completed"** Fiscal Year is one that has
   ended.
8. **"Threshold"** means US$30,000,000. A Licensee Group **"exceeds the Threshold"** for a completed Fiscal Year if,
   for that Fiscal Year, either its Gross Revenue is more than US$30,000,000 or its Capital Raised is more than
   US$30,000,000. The two measures are tested separately and are not added together. A Licensee Group is **"over the
   Threshold"** if it exceeded the Threshold for its most recently completed Fiscal Year, and **"at or below the
   Threshold"** otherwise.
9. **"Licensee Product"** means a product, application, system or service that the Licensee Group develops, owns or
   operates, that has substantial functionality and value beyond the Software, and to which the Software contributes
   only as a component. A library, SDK, framework, toolkit, code generator, plug-in or hosted or managed service
   whose primary purpose or value is to provide the functionality of the Software (or of any significant part of it)
   to developers or to third parties is not a Licensee Product.
10. **"Use"** means to download, install, run, execute, load, link to, import, reference as a package or build
    dependency, compile, or otherwise exercise the functionality of the Software, including running it on behalf of
    others in a hosted service. Software that runs in a Licensee Product that the Licensee Group distributes, sells,
    hosts or operates, or that was developed for the Licensee Group, is Used by the Licensee Group.
11. **"Modify"** means to change, add to, delete from, adapt, rewrite, translate, port or otherwise alter any part of the
    Software in source or object form. A **"Modification"** is the result.
12. **"Fork"** means any copy of all or any part of the Software that is Modified, maintained, published or
    distributed separately from Licensor's official repositories and packages, including:
    1. a copy of a repository, branch, package or source tree of the Software that is kept, developed or published
       apart from Licensor's official repository;
    2. a Modification of the Software, other than a Permitted Patch (Section 3.4) or a Build Transformation (Section 3.3);
    3. a port or translation of the Software, or of any significant part of it, into another programming language,
       platform or runtime, whether made by hand, by a tool, or by an artificial intelligence or machine learning system;
    4. a Competing Offering.
13. **"Derivative Work"** means any work that is based on, derived from, adapted from or translated from the Software,
    whether or not it is a derivative work under applicable copyright law, other than a Licensee Product that only Uses
    the Software as this License permits.
14. **"Competing Offering"** means any library, SDK, framework, toolkit, code generator, protocol implementation,
    specification, plug-in or hosted or managed service that provides functionality the same as or substantially similar
    to the Software or to any significant part of it, and that was created, in whole or in part, by copying, translating
    or porting the Software, or by using the Software's source code, internal documentation or Specification Material as
    a reference, a template, or as training, fine-tuning, prompt, retrieval or other input data for any person, tool or
    artificial intelligence or machine learning system. Material made before the person creating it had any access to
    the Software is not a Competing Offering by reason of this definition.
15. **"Specification Material"** means the specifications, protocol descriptions, wire-format definitions, schemas and
    design documents included in the Software, other than Separately Licensed Specifications.

    **"Separately Licensed Specification"** means a specification that Licensor publishes under a separate
    specification license (such as the Objective Holdings Specification License) and identifies as covered by it. Each
    such specification is governed by its own license and not by this License (Section 4.5).
16. **"Contribution"** means any work of authorship, including code, documentation, tests, issues text and suggestions,
    that a person intentionally submits to Licensor for inclusion in the Software, including through a pull request,
    patch, issue or comment on any of Licensor's repositories.
17. **"Contribution Fork"** means a Fork that meets every condition of Section 4.2.
18. **"Third-Party Component"** means any file, module, package or binary in or with the Software that is identified in
    the Software (by its own license header, a license file next to it, or a third-party notices file) as licensed by a
    person other than Licensor under another license.
19. **"Generated Output"** means source code or other material that a code generator in the Software produces from the
    Licensee's own input (for example its schemas, contracts or annotated types) when the Licensee runs it. It does not
    include OpenProofs Output.

    **"OpenProofs Output"** means everything that the Software published by Licensor under the name OpenProofs produces
    from the Licensee's own code, specifications, proofs or tests when the Licensee runs it, including generated Lean
    files, test cases, comparisons, reports and evidence files. The Licensee's own code does not include the Software, a
    Fork or a Derivative Work, even when it is vendored in or referenced by the Licensee's project. Output produced from
    those is not OpenProofs Output and stays under the terms of its source.
20. **"Effective Date"** means the date of the first release or repository revision of the Software that includes this
    License.

"Including" means "including without limitation". Headings are for convenience only.

## 2. Acceptance

Viewing the Software on a website where Licensor publishes it does not require acceptance. Any other exercise of rights
in the Software, including downloading, cloning, copying, building, installing, Using or Modifying it, or using it as
input to any tool or artificial intelligence or machine learning system, means you accept this License. If you do not
accept it, you have no right to do any of those things.

## 3. Free license (Licensee Groups at or below the Threshold)

### 3.1 Grant

Subject to your compliance with this License, and only while your Licensee Group is at or below the Threshold (or
within a Grace Period under Section 5), Licensor grants you a worldwide,
non-exclusive, non-transferable, non-sublicensable (except as stated in Section 3.5), royalty-free, revocable (only as
stated in this License) license to:

1. Use the Software, for any lawful purpose, as a component of one or more Licensee Products or for your own internal
   development, testing and evaluation;
2. reproduce the Software unmodified to the extent needed for that Use, including keeping copies in internal package
   caches, mirrors and artifact repositories and in build systems;
3. vendor an unmodified copy of the Software into the source tree of a Licensee Product solely as a build input of that
   Licensee Product, with this License and all notices intact;
4. distribute the Software unmodified, in object form or as vendored source under item 3, only as an embedded
   component of a Licensee Product and not on its own; and
5. copy and Modify the example code snippets in the Software's README files, documentation and `example` or `samples`
   folders ("**Sample Code**") into a Licensee Product, solely to Use the Software in that Licensee Product.

### 3.2 Conditions on distribution

When you distribute a Licensee Product that contains the Software or Generated Output, you must:

1. keep every copyright, license and notice text in the Software, and include this License (or a link to it in the
   Software's official repository) and the notice "Includes software licensed by Objective Holdings Inc. under the
   Objective Holdings Source-Available License 1.0" in the Licensee Product's third-party notices, legal notices or
   documentation;
2. not grant any recipient rights in the Software broader than this License allows; and
3. bind your recipients only to Use the Software as part of the Licensee Product (Section 3.5).

### 3.3 Build Transformations

Automated transformations applied by a standard build tool chain to a Licensee Product as a whole, such as compilation,
ahead-of-time compilation, linking, trimming, tree shaking, minification, bundling, obfuscation and code signing, are not
Modifications of the Software, provided you do not use them to extract, isolate or repackage the Software or any part
of it for Use outside that Licensee Product.

### 3.4 Permitted Patches

You may Modify your own copy of the Software only to correct a defect, to fix a security vulnerability, or to make the
Software build and run on your platform or tool chain ("**Permitted Patch**"), provided that the Permitted Patch:

1. adds no new feature and no new public interface, and does not change the Software's public behavior other than to
   correct the defect or vulnerability;
2. is used only inside the Licensee Group, and is distributed, if at all, only in object form inside a Licensee Product
   under Section 3.1(4); and
3. is never published, disclosed or distributed in source form outside the Licensee Group, except as a Contribution to
   Licensor.

Licensor asks, but does not require, that you send each Permitted Patch to Licensor as a Contribution.

### 3.5 Recipients of Licensee Products

A person who receives or uses a Licensee Product from you (an "**End User**") may Use the Software as part of that
Licensee Product, without a license of its own from Licensor, solely to use the Licensee Product. This permission does
not cover:

1. any Use of the Software apart from the Licensee Product, including Use as a library or dependency of anything else;
2. a Licensee Product that was developed, customized or is operated primarily for one End User and its Affiliates
   (a "**Dedicated Product**"). For a Dedicated Product, that End User's Licensee Group is a Licensee that Uses the
   Software, and needs a commercial license if it is over the Threshold; or
3. any arrangement whose main purpose is to let a Licensee Group over the Threshold Use the Software without a
   commercial license.

### 3.6 Generated Output

You own the inputs you give to the Software's code generators. You may Use, reproduce, Modify and distribute Generated
Output as part of a Licensee Product, on the same terms and subject to the same Threshold as the Software. To the
extent Generated Output reproduces any part of the Software (such as templates, runtime code or helper types), that part
remains the Software. You may not use Generated Output, or a code generator in the Software, to create a Competing
Offering.

As between you and Licensor, OpenProofs Output belongs to you. The Threshold, the first paragraph of this Section and
Section 3.2 do not apply to it. To the extent OpenProofs Output reproduces OpenProofs' own output templates, Licensor
grants you a worldwide, non-exclusive, royalty-free, perpetual and irrevocable license to use, reproduce, Modify,
distribute and sublicense that text as part of the OpenProofs Output. This does not allow anyone to use that text apart
from the OpenProofs Output or to create a Competing Offering, and Section 4.1 continues to apply to that text. That
license, and your ownership, survive the end of this License. They do not cover the libraries, tools and other parts of
the Software that OpenProofs Output refers to or needs in order to run, which remain the Software.

### 3.7 Evaluation by Licensee Groups over the Threshold

A Licensee Group over the Threshold may Use the Software internally, not in production and without distribution,
solely to evaluate whether to buy a commercial license, for one period of no more than 60 days per Licensee Group per
major version of the Software. This evaluation right gives no other right under Section 3.1.

## 4. Forks, Derivative Works and Competing Offerings

### 4.1 Prohibition

Except as Sections 3, 4.2 and 4.5 expressly allow, and whatever your Gross Revenue or Capital Raised, you may not, and may not allow, help or
cause any person to:

1. create, keep, maintain, Modify, publish, distribute, sell, license or make available a Fork or a Derivative Work;
2. create, publish, distribute, sell, license, host, operate or make available a Competing Offering;
3. port or translate the Software, or any significant part of it, into another programming language, platform or
   runtime, by any means;
4. use the Software, its source code, internal documentation or Specification Material as training, fine-tuning,
   prompt, retrieval or other input data for any artificial intelligence or machine learning system for the purpose of,
   or with the result of, producing a Fork, Derivative Work or Competing Offering, or output that reproduces any
   significant part of the Software;
5. provide the Software, or any part of it, to third parties as a hosted or managed service whose primary value is the
   functionality of the Software;
6. remove, disable or circumvent any license key, notice, attribution or technical limitation in the Software; or
7. distribute the Software, in source or object form, other than as an embedded component of a Licensee Product under
   Section 3.1(4).

Using Software functionality through its public interfaces in your own original code, and writing your own original
code that interoperates with the Software, is not a Derivative Work and is not prohibited by this Section, provided that
code is not a Competing Offering.

### 4.2 The single exception: Contribution Forks

You may create a Fork of a repository of the Software on a source code hosting service (for example by using that
service's "fork" feature), and clone and Modify it, only if all of the following are true:

1. its only purpose is to prepare one or more Contributions to Licensor's official repository;
2. you submit the Contribution to Licensor's official repository within 90 days after you create the Fork, or you delete
   the Fork at the end of those 90 days;
3. you do not Use it, or any Modification in it, in production, in a Licensee Product, or for any purpose other than
   preparing, testing and submitting the Contribution;
4. you do not distribute, package or publish it other than by keeping it on the hosting service for review of the
   Contribution; and
5. you delete it, or make it private and stop using it, within 30 days after the last pull request or patch made from
   it is merged, closed or rejected, or immediately when Licensor asks you in writing.

A Contribution Fork remains subject to every other term of this License.

### 4.3 What is not a Fork

None of the following is a Fork by itself, provided it complies with Section 3:

1. Using the Software as a package or build dependency of a Licensee Product;
2. vendoring an unmodified copy under Section 3.1(3), or keeping unmodified copies in internal caches, mirrors and
   artifact repositories under Section 3.1(2);
3. a Permitted Patch under Section 3.4, a Build Transformation under Section 3.3, Sample Code under Section 3.1(5) or
   Generated Output or OpenProofs Output under Section 3.6;
4. a Contribution Fork under Section 4.2;
5. a copy that a source code hosting service, package registry or archive makes in its normal operation under its own
   terms of service, to the extent those terms grant rights that this License cannot limit (Section 4.4).

### 4.4 Hosting service terms

A hosting service's terms (for example the right of other users to view and fork public repositories through that
service) may let users make copies within that service. Those terms grant only what they grant. They do not permit
Using, cloning, Modifying, building, packaging, publishing or distributing the Software outside that service, and every
such act is governed by this License.

### 4.5 Separately Licensed Specifications

An implementation of a Separately Licensed Specification that is made from that specification under its license is not
a Fork, Derivative Work or Competing Offering under this License, and Section 4.1 does not apply to it, provided the
implementation does not copy, translate or port any part of the Software (other than the material that the
specification license itself covers). Using the Software's code, tests or tools as a reference, template or AI input
for that implementation remains subject to Section 4.1. A Separately Licensed Specification grants no right in the
Software, and this License grants no right in a Separately Licensed Specification.

## 5. Threshold (revenue or capital raised)

### 5.1 Crossing the Threshold

If the Licensee Group exceeds the Threshold for a completed Fiscal Year (by Gross Revenue, by Capital Raised, or both),
then:

1. the free license in Section 3.1 continues until the end of the 90th day after the last day of that Fiscal Year (the
   "**Grace Period**");
2. within the Grace Period, the Licensee must notify Licensor in writing (Section 13) that it has exceeded the Threshold
   and by which measure, and must either obtain a commercial license or stop all Use of the Software and delete all copies of it;
3. if, when the Grace Period ends, the Licensee has neither obtained a commercial license nor stopped Use and deleted all
   copies, the free license ends automatically for every member of the Licensee Group, without notice.

A Licensee Group that already exceeded the Threshold in its most recently completed Fiscal Year when it first
Uses the Software has no free license and no Grace Period, except for evaluation under Section 3.7.

### 5.2 Changes in the Licensee Group

If a Legal Entity becomes a member of a Licensee Group (for example by acquisition, merger or a change of Control), the
Gross Revenue and Capital Raised of the combined Licensee Group are measured for its most recently completed Fiscal Year
as though the combination had existed throughout that year. If the combined Licensee Group exceeds the Threshold on that
basis, the Grace Period ends on the 90th day after the date the combination took effect.

### 5.3 Falling below the Threshold

If a Licensee Group that held a commercial license does not exceed the Threshold (by either measure) for a completed
Fiscal Year, the free license applies again from the first day of the next Fiscal Year, without affecting any obligation
under the commercial license.

### 5.4 Anti-avoidance

Any structure, transaction or arrangement whose main purpose, or one of whose main purposes, is to bring Use of the
Software within the free license when it would otherwise not be (for example by splitting a business among entities,
holding the Software in an entity formed for that purpose, using a contractor, reseller or nominee, or using a Dedicated
Product, or by timing, splitting or routing a financing through a person outside the Licensee Group so that less
than the amount raised is received by the Licensee Group in one Fiscal Year) is disregarded, and the Gross Revenue and
Capital Raised of every person that benefits from the Use or the financing are aggregated.

### 5.5 Verification

1. On Licensor's written request, made no more than once in any 12-month period, the Licensee must within 30 days give
   Licensor a written statement, signed by an officer (or, for an individual, by the individual), of the Licensee Group's
   Gross Revenue and Capital Raised for its most recently completed Fiscal Year and of the Licensee Products in which it
   Uses the Software, with reasonable supporting evidence. Audited or publicly filed financial statements (including
   their cash-flow statement and notes on financing) are sufficient evidence of Gross Revenue and Capital Raised.
2. If Licensor disputes the statement in good faith, an independent certified public accountant chosen by Licensor and
   reasonably acceptable to the Licensee may verify it, on reasonable notice, during normal business hours, and under a
   written duty of confidentiality, and may report to Licensor only whether the Licensee Group exceeded the
   Threshold, by which measure and in which Fiscal Year. Licensor pays for the verification unless it shows that the Licensee Group
   exceeded the Threshold without a commercial license, in which case the Licensee pays it.
3. Licensor will keep information received under this Section confidential and use it only to verify and enforce this
   License.

### 5.6 Unlicensed Use over the Threshold

Use of the Software by a Licensee Group over the Threshold after the Grace Period without a commercial license
is outside this License and infringes Licensor's rights. Without limiting Licensor's other remedies, the Licensee Group
owes Licensor the fees of Licensor's then-current commercial license for the whole period of that Use.

## 6. Commercial license

Commercial licenses are available from Licensor on separate written terms. Contact:
`licensing@git.objective.holdings`. A commercial license is effective only when signed or confirmed in
writing by Licensor; this License does not set or promise any price or term for it.

## 7. Contributions

Licensor accepts Contributions only under the Objective Holdings Contributor License Agreement published in the
Software's official repository (the "**CLA**"). By submitting a Contribution you agree to the CLA. If for any reason the
CLA does not apply to a Contribution, you grant Licensor, by submitting it, the licenses and waivers set out in the CLA as
though you had signed it. Licensor has no obligation to accept, review, merge or credit any Contribution.

## 8. Trademarks

This License grants no right to use any trade name, trademark, service mark, logo or product name of Licensor
(including "Objective Holdings", "OpenTransport", "OpenEndpoints", "OpenSerializers", "MinimalSerializers",
"OpenCertificates" and "OpenProxy"), except to describe truthfully the origin of the Software and in the notices that
Section 3.2 requires. You may not use them to name, endorse or promote any product, service or Fork.

## 9. Patents

1. Licensor grants you, for as long as you hold a license under Section 3 and only for the Use that Section 3 permits,
   a worldwide, non-exclusive, royalty-free license under those patent claims owned or licensable by Licensor that are
   necessarily infringed by the Software as Licensor provides it, to make, have made, use, sell, offer for sale, import
   and otherwise transfer Licensee Products that contain it.
2. If you or any member of your Licensee Group start, join, fund or voluntarily assist any lawsuit, claim, counterclaim,
   cross-claim or administrative proceeding against Licensor, any of its Affiliates or any licensee of the Software,
   alleging that the Software or any Use of it infringes any patent, copyright or other intellectual property right,
   then every license granted to your Licensee Group under this License ends automatically on the date that action is
   started.

## 10. No warranty; limitation of liability

1. THE SOFTWARE IS PROVIDED "AS IS" AND "AS AVAILABLE", WITHOUT WARRANTY OR CONDITION OF ANY KIND, EXPRESS, IMPLIED OR
   STATUTORY, INCLUDING ANY WARRANTY OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, TITLE, NON-INFRINGEMENT,
   ACCURACY, SECURITY OR UNINTERRUPTED OR ERROR-FREE OPERATION. YOU BEAR THE ENTIRE RISK OF USING THE SOFTWARE.
2. TO THE MAXIMUM EXTENT PERMITTED BY LAW, LICENSOR AND ITS AFFILIATES, CONTRIBUTORS, OFFICERS, EMPLOYEES AND AGENTS
   WILL NOT BE LIABLE FOR ANY INDIRECT, INCIDENTAL, SPECIAL, CONSEQUENTIAL, EXEMPLARY OR PUNITIVE DAMAGES, OR FOR ANY
   LOSS OF PROFITS, REVENUE, DATA, GOODWILL OR BUSINESS, ARISING OUT OF OR RELATING TO THIS LICENSE OR THE SOFTWARE,
   UNDER ANY THEORY OF LIABILITY, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGES.
3. TO THE MAXIMUM EXTENT PERMITTED BY LAW, THE TOTAL LIABILITY OF LICENSOR AND ITS AFFILIATES, CONTRIBUTORS, OFFICERS,
   EMPLOYEES AND AGENTS ARISING OUT OF OR RELATING TO THIS LICENSE OR THE SOFTWARE WILL NOT EXCEED US$100.
4. Some jurisdictions do not allow the exclusion or limitation of certain warranties or damages; in those jurisdictions
   the exclusions and limits apply to the greatest extent the law allows.

## 11. Third-Party Components

Third-Party Components are licensed to you by their owners under their own licenses, not under this License, and
nothing in this License restricts any right those licenses give you in the Third-Party Components themselves. Your
rights in the Software outside the Third-Party Components, and in the selection, arrangement and Modification of
Third-Party Components that Licensor made, remain governed by this License.

## 12. Term and termination

1. This License applies from your first exercise of rights under it until it ends under this Section or Sections 5 or 9.
2. If you breach this License (other than Section 4), and do not cure the breach within 30 days after Licensor gives you
   written notice of it, every license granted to your Licensee Group under this License ends automatically at the end
   of that period. Licensor need give notice of the same kind of breach only once; a later breach of the same kind ends
   the license without a cure period.
3. If you breach Section 4, every license granted to your Licensee Group under this License ends automatically and
   immediately, without notice and without a cure period. Licensor may, in its sole discretion and only in a signed
   writing, reinstate it.
4. When a license ends, you must stop all Use of the Software, stop distributing it, and delete every copy of the
   Software and of any Fork, Derivative Work or Competing Offering in your possession or control. Copies already
   distributed to End Users of a Licensee Product before the end, in compliance with this License, may continue to be
   used by those End Users under Section 3.5. No duty in this License to stop using or to delete copies applies to
   OpenProofs Output.
5. The last paragraph of Section 3.6 and Sections 1, 4, 5.5, 5.6, 8, 10, 11, 12.4, 12.5 and 14 survive the end of this License.
6. Licensor may seek injunctive or other equitable relief for any breach or threatened breach of Section 4 or Section 5, in addition to any other remedy, without posting a bond where the law allows. In any action to
   enforce this License, the prevailing party may recover its reasonable legal fees and costs.

## 13. Notices

Notices to Licensor must be in writing and sent by email to `licensing@git.objective.holdings` and, for a
notice under Sections 5 or 12, also by post to Objective Holdings Inc., 202 Welcome Hill Rd., West Chesterfield, NH 03466. Licensor may give
notices to you at any email or postal address you have given Licensor or that you publish, or, if it has none, by a
public notice in the Software's official repository.

## 14. General

1. **Versions.** Each release or repository revision of the Software is licensed under the license that accompanies it.
   Licensor may publish new versions of this License; a new version applies only to releases and revisions that include
   it.
2. **Prior versions.** Releases and revisions of the Software that Licensor made available under a different license
   before the Effective Date remain available, to those who received them, under that license, for those releases and
   revisions only. This License applies to every release and revision on or after the Effective Date, including changes
   that are applied to or merged with earlier code.
3. **Assignment.** You may not assign or transfer this License or any right under it, by operation of law or otherwise,
   except to a successor to all or substantially all of the business or assets of the Licensee in which the Software is
   Used, who agrees in writing to this License; the successor's Licensee Group is then measured under Section 5.2.
   Licensor may assign this License freely.
4. **Reservation of rights.** All rights not expressly granted are reserved by Licensor. No right or license is granted
   by implication, estoppel, exhaustion or otherwise.
5. **Compliance with law.** You are responsible for complying with all laws that apply to your Use of the Software,
   including export control and sanctions laws.
6. **Waiver.** A failure or delay by Licensor to enforce any term is not a waiver of it.
7. **Severability.** If any term of this License is held invalid or unenforceable, it is to be enforced to the maximum
   extent permissible and reformed only to the extent needed to make it enforceable, and the rest of this License stays
   in effect. In particular, if any part of the definition of Fork, Derivative Work or Competing Offering is held
   unenforceable, the rest of Section 4 still applies.
8. **Mandatory law.** Nothing in this License limits a right that applicable law gives you and that cannot be excluded
   by contract (such as a statutory right to observe, study or test the functioning of a program or to decompile it for
   interoperability), but only to the extent of that mandatory right.
9. **Governing law and venue.** This License is governed by the laws of New Hampshire, USA,
   excluding its conflict-of-laws rules and the United Nations Convention on Contracts for the International Sale of
   Goods. The state and federal courts located in New Hampshire have exclusive
   jurisdiction over any dispute arising out of or relating to this License, and each party consents to their
   jurisdiction, except that Licensor may seek injunctive relief in any court of competent jurisdiction.
10. **Entire agreement.** This License, together with the CLA for Contributions, is the entire agreement between you and
    Licensor about the Software and supersedes every prior or contemporaneous statement about it. Only a written
    agreement signed by Licensor (such as a commercial license) can vary it, and to the extent of a conflict that
    signed agreement controls.
11. **Language.** This License is written in English. Any translation is for convenience only, and the English text
    controls.

End of the Objective Holdings Source-Available License, Version 1.0.
