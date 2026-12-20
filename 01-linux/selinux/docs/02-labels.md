# Serve a custom path with a persistent label

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use a fresh enforcing VM with httpd, curl, audit and policycoreutils-python-utils. Keep the web service limited to the isolated lab. Check /srv/hb-site and /etc/httpd/conf.d/handbook.conf are unused. Record service state and local label rules. The example maps one URL to a read-only directory and restricts it to local clients. The default server may still bind other addresses, so keep the VM disconnected from public networks.

## Lab

```bash
sudo install -d -m 0755 /srv/hb-site
printf 'handbook\n' | sudo tee /srv/hb-site/index.html
sudo chmod 0644 /srv/hb-site/index.html
sudo install -m 0644 01-linux/selinux/config/handbook.conf /etc/httpd/conf.d/handbook.conf
sudo apachectl configtest
sudo systemctl restart httpd
curl -i http://127.0.0.1/handbook/
ls -Zd /srv/hb-site /srv/hb-site/index.html
sudo ausearch -m AVC -ts recent -i
# Add only when the path has no matching local rule and the label is wrong.
sudo semanage fcontext -a -t httpd_sys_content_t '/srv/hb-site(/.*)?'
sudo restorecon -Rv /srv/hb-site
matchpathcon -V /srv/hb-site/index.html
curl -i http://127.0.0.1/handbook/
```

## Read the result and recover

Expect HTTP 200 and handbook after the correction. Initial status can vary by existing policy. A 403 also occurs for Apache rules or missing directory traversal. Do not assume every 403 is an AVC. semanage defines the persistent expectation. restorecon applies it. A chcon-only change may be lost after restorecon or relabeling. Verify again after a restart.

To undo, remove only the test Apache snippet, check configuration and restore the earlier service state. Delete only the mapping added here with `sudo semanage fcontext -d '/srv/hb-site(/.*)?'`, run restorecon again and remove the owned sample file and empty directory.

## Reference

[Technical documentation](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html-single/using_selinux/index)

[Linux index](../../overview/docs/00-index.md) · [Read SELinux mode, domains and file labels](01-context.md) · [Review ports, booleans and container labels](03-policy.md)
