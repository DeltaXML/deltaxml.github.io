// The nav on phones: the bar at the top of the page shows the current page, and its button shows the nav as a panel
// below it, over the content - custom.css hides the nav otherwise. A link in the nav, the button again, or Escape
// closes the panel. On wider screens the bar isn't shown, and the nav is the left-hand column, as it always was.
(function () {
	const button = document.querySelector('.nav-toggle');
	const nav = button && document.getElementById(button.getAttribute('aria-controls'));
	if (!nav) {
		return;
	}
	const bar = button.closest('.nav-bar');

	function isOpen() {
		return button.getAttribute('aria-expanded') === 'true';
	}

	function setOpen(open) {
		if (open) {
			// the panel starts below the bar, wherever the bar is - at the top of the screen when the page is scrolled
			nav.style.top = bar.getBoundingClientRect().bottom + 'px';
		}
		nav.classList.toggle('open', open);
		document.body.classList.toggle('nav-open', open);
		button.setAttribute('aria-expanded', String(open));
	}

	button.addEventListener('click', () => {
		setOpen(!isOpen());
		if (isOpen()) {
			// the current page's link, in the middle of the panel - it may be far down the list
			const current = nav.querySelector('a[aria-current="page"]');
			if (current) {
				nav.scrollTop = current.offsetTop - nav.clientHeight / 2;
			}
		}
	});

	nav.addEventListener('click', (event) => {
		if (event.target.closest('a')) {
			setOpen(false);
		}
	});

	// Escape in the search box is search.js's: it closes the results, then leaves the box
	document.addEventListener('keydown', (event) => {
		if (event.key === 'Escape' && isOpen() && !event.target.closest('.search')) {
			setOpen(false);
			button.focus();
		}
	});

	// a search result on this page changes only the hash
	window.addEventListener('hashchange', () => isOpen() && setOpen(false));

	// the window made wider than a phone's: the nav is the column again
	window.matchMedia('(max-width: 768px)').addEventListener('change', (event) => {
		if (!event.matches && isOpen()) {
			setOpen(false);
		}
	});
})();
