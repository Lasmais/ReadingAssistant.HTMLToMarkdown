The Reading Assistant HTML parser converts HTML content into markdown, a displayable format without redundant elements. The package also includes unit tests. Should the parser skip an HTML element during import, you can add support for it and submit your changes as a pull request. Pull request needs to include unit test with following code
`<link rel="canonical" href="https://<link_to_affect_page>">`

Currently, the Reading Assistant application supports most complex types, such as nested markdown lists. For the time being, however, it does not support tables within lists. If you encounter an unsupported markdown issue in the Reading Assistant application, please contact support.
