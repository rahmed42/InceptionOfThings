run:
	sudo ./scripts/setup.sh

re: flush
	make run

clean:
	sudo ./scripts/reset.sh

flush: clean
	sudo gitlab-ctl cleanse
	sudo rm -rf /var/opt/gitlab /etc/gitlab /var/log/gitlab

k3d-list:
	sudo k3d cluster list
	sudo k3d node list

gitlab-status:
	sudo gitlab-ctl status

gitlab-restart:
	sudo gitlab-ctl restart

