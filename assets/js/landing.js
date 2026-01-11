/* ============================================================
   VROOMX TMS - Landing Page JavaScript
   ============================================================ */

document.addEventListener('DOMContentLoaded', () => {
  // Initialize all modules
  initNavigation();
  initModal();
  initScrollAnimations();
  initSmoothScroll();
});

/* ==================== NAVIGATION ==================== */
function initNavigation() {
  const nav = document.getElementById('nav');
  const mobileToggle = document.getElementById('mobileToggle');
  const navLinks = document.getElementById('navLinks');

  // Scroll effect
  let lastScroll = 0;
  window.addEventListener('scroll', () => {
    const currentScroll = window.pageYOffset;

    // Add scrolled class
    if (currentScroll > 50) {
      nav.classList.add('scrolled');
    } else {
      nav.classList.remove('scrolled');
    }

    lastScroll = currentScroll;
  });

  // Mobile menu toggle
  if (mobileToggle) {
    mobileToggle.addEventListener('click', () => {
      mobileToggle.classList.toggle('active');
      navLinks.classList.toggle('active');
    });
  }
}

/* ==================== MODAL ==================== */
function initModal() {
  const modal = document.getElementById('loginModal');
  const modalClose = document.getElementById('modalClose');
  const loginBtn = document.getElementById('loginBtn');
  const getStartedBtn = document.getElementById('getStartedBtn');
  const heroTrialBtn = document.getElementById('heroTrialBtn');
  const pricingTrialBtn = document.getElementById('pricingTrialBtn');
  const ctaTrialBtn = document.getElementById('ctaTrialBtn');
  const loginForm = document.getElementById('loginForm');

  // Open modal buttons
  const openModalBtns = [loginBtn, getStartedBtn, heroTrialBtn, pricingTrialBtn, ctaTrialBtn];

  openModalBtns.forEach(btn => {
    if (btn) {
      btn.addEventListener('click', (e) => {
        e.preventDefault();
        openModal();
      });
    }
  });

  // Close modal
  if (modalClose) {
    modalClose.addEventListener('click', closeModal);
  }

  // Close on overlay click
  if (modal) {
    modal.addEventListener('click', (e) => {
      if (e.target === modal) {
        closeModal();
      }
    });
  }

  // Close on Escape key
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && modal.classList.contains('active')) {
      closeModal();
    }
  });

  // Form submission
  if (loginForm) {
    loginForm.addEventListener('submit', (e) => {
      e.preventDefault();
      // Redirect to app on successful login
      window.location.href = 'app.html';
    });
  }

  function openModal() {
    modal.classList.add('active');
    document.body.style.overflow = 'hidden';

    // Focus first input
    setTimeout(() => {
      const firstInput = modal.querySelector('input');
      if (firstInput) firstInput.focus();
    }, 300);
  }

  function closeModal() {
    modal.classList.remove('active');
    document.body.style.overflow = '';
  }
}

/* ==================== SCROLL ANIMATIONS ==================== */
function initScrollAnimations() {
  const animatedElements = document.querySelectorAll('[data-animate]');

  if ('IntersectionObserver' in window) {
    const observer = new IntersectionObserver((entries) => {
      entries.forEach((entry, index) => {
        if (entry.isIntersecting) {
          // Stagger animation
          setTimeout(() => {
            entry.target.classList.add('animated');
          }, index * 100);
          observer.unobserve(entry.target);
        }
      });
    }, {
      threshold: 0.1,
      rootMargin: '0px 0px -50px 0px'
    });

    animatedElements.forEach(el => observer.observe(el));
  } else {
    // Fallback for older browsers
    animatedElements.forEach(el => el.classList.add('animated'));
  }
}

/* ==================== SMOOTH SCROLL ==================== */
function initSmoothScroll() {
  const links = document.querySelectorAll('a[href^="#"]');

  links.forEach(link => {
    link.addEventListener('click', (e) => {
      const href = link.getAttribute('href');

      if (href === '#') return;

      const target = document.querySelector(href);

      if (target) {
        e.preventDefault();

        const navHeight = document.getElementById('nav').offsetHeight;
        const targetPosition = target.getBoundingClientRect().top + window.pageYOffset - navHeight - 20;

        window.scrollTo({
          top: targetPosition,
          behavior: 'smooth'
        });

        // Close mobile menu if open
        const navLinks = document.getElementById('navLinks');
        const mobileToggle = document.getElementById('mobileToggle');
        if (navLinks && navLinks.classList.contains('active')) {
          navLinks.classList.remove('active');
          mobileToggle.classList.remove('active');
        }
      }
    });
  });
}

/* ==================== UTILITY FUNCTIONS ==================== */

// Debounce function for performance
function debounce(func, wait = 10) {
  let timeout;
  return function executedFunction(...args) {
    const later = () => {
      clearTimeout(timeout);
      func(...args);
    };
    clearTimeout(timeout);
    timeout = setTimeout(later, wait);
  };
}

// Throttle function for scroll events
function throttle(func, limit = 100) {
  let inThrottle;
  return function(...args) {
    if (!inThrottle) {
      func.apply(this, args);
      inThrottle = true;
      setTimeout(() => inThrottle = false, limit);
    }
  };
}

/* ==================== DEMO VIDEO MODAL ==================== */
const watchDemoBtn = document.getElementById('watchDemoBtn');

if (watchDemoBtn) {
  watchDemoBtn.addEventListener('click', () => {
    // In production, this would open a video modal
    // For now, show an alert
    alert('Demo video coming soon! Contact us for a personalized demo.');
  });
}

/* ==================== PARALLAX EFFECT ==================== */
window.addEventListener('scroll', throttle(() => {
  const scrolled = window.pageYOffset;
  const heroGradient = document.querySelector('.hero-gradient');

  if (heroGradient && scrolled < window.innerHeight) {
    heroGradient.style.transform = `translateY(${scrolled * 0.3}px)`;
  }
}, 16));

/* ==================== COUNTER ANIMATION ==================== */
function animateCounter(element, target, duration = 2000) {
  const start = 0;
  const startTime = performance.now();

  function update(currentTime) {
    const elapsed = currentTime - startTime;
    const progress = Math.min(elapsed / duration, 1);
    const easeOutQuad = 1 - (1 - progress) * (1 - progress);
    const current = Math.floor(easeOutQuad * target);

    element.textContent = current;

    if (progress < 1) {
      requestAnimationFrame(update);
    } else {
      element.textContent = target;
    }
  }

  requestAnimationFrame(update);
}

// Animate stats when in view
const statValues = document.querySelectorAll('.stat-value[data-count]');
if (statValues.length > 0) {
  const statsObserver = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        const target = parseInt(entry.target.dataset.count);
        animateCounter(entry.target, target);
        statsObserver.unobserve(entry.target);
      }
    });
  }, { threshold: 0.5 });

  statValues.forEach(stat => statsObserver.observe(stat));
}

/* ==================== KEYBOARD NAVIGATION ==================== */
document.addEventListener('keydown', (e) => {
  // Open login modal with Ctrl/Cmd + L
  if ((e.ctrlKey || e.metaKey) && e.key === 'l') {
    e.preventDefault();
    const loginBtn = document.getElementById('loginBtn');
    if (loginBtn) loginBtn.click();
  }
});

/* ==================== PRELOADER (Optional) ==================== */
window.addEventListener('load', () => {
  document.body.classList.add('loaded');
});
