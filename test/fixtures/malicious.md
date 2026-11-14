# Malicious Document

[js link](javascript:alert(1))
[file link](file:///etc/passwd)
[intent link](intent://scan/#Intent;scheme=zxing;end)
[custom link](myapp://do-something)
[data link](data:text/html,payload)
[safe link](https://example.com/safe)

<script>alert('block script')</script>

<iframe src="https://evil.example"></iframe>

Inline <img src="x" onerror="alert(1)"> html and <b>bold tag</b>.

<!-- hidden comment -->

![traversal](../../secret.png)
![encoded traversal](%2e%2e/%2e%2e/secret.png)
![absolute](/etc/passwd)
![file scheme](file:///etc/passwd)
![tracker](https://tracker.example/pixel.png)
